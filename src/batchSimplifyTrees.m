function results = batchSimplifyTrees(qsm_mat_files, output_dir, angle_thresholds, max_order)
% BATCHSIMPLIFYTREES  Simplify multiple QSM .mat files at one or more angles.
%
% For every QSM file and every angle threshold, calls simplifyQSM and saves
% the result to <output_dir>/modqsm/.
%
% Syntax:
%   results = batchSimplifyTrees(qsm_mat_files, output_dir, angle_thresholds)
%   results = batchSimplifyTrees(qsm_mat_files, output_dir, angle_thresholds, max_order)
%
% Inputs:
%   qsm_mat_files    - cell array of paths to *_qsm.mat files
%                      (output of batchConvertTrees)
%                      OR a struct array with a .mat_path field
%                      (direct output of batchConvertTrees)
%   output_dir       - root output folder; modqsm files go into
%                      <output_dir>/modqsm/
%   angle_thresholds - vector of angle thresholds in degrees, e.g. [10 20 30]
%   max_order        - (optional) maximum BranchOrder to retain.
%                      Default = Inf (keep all orders).
%
% Output:
%   results - struct array with one entry per (file × angle) combination:
%     .tree_name       - tree name stem (e.g. 'tree_1')
%     .angle           - angle threshold used
%     .mat_path        - path to saved modqsm .mat file ('' on failure)
%     .n_cyl_orig      - original cylinder count
%     .n_cyl_simplified- simplified cylinder count
%     .reduction_pct   - reduction in cylinder count [%]
%     .success         - logical
%     .error_msg       - error message ('' on success)
%
% Example:
%   % After running batchConvertTrees:
%   results = batchSimplifyTrees(convert_results, 'output', [10 20 30]);
%
%   % Or pass file paths directly:
%   files = dir(fullfile('output','qsm','*_qsm.mat'));
%   paths = fullfile({files.folder},{files.name});
%   results = batchSimplifyTrees(paths, 'output', [15 30]);
%
% See also: simplifyQSM, batchConvertTrees

% ---- defaults -----------------------------------------------------------
if nargin < 4; max_order = Inf; end

% ---- normalise qsm_mat_files to cell array of paths --------------------
if isstruct(qsm_mat_files)
    % Direct output of batchConvertTrees: filter to successful ones
    ok    = [qsm_mat_files.success];
    paths = {qsm_mat_files(ok).mat_path};
else
    paths = qsm_mat_files;   % already a cell array
end

nFiles  = numel(paths);
nAngles = numel(angle_thresholds);
nTotal  = nFiles * nAngles;

% ---- ensure modqsm output folder exists --------------------------------
modqsm_dir = fullfile(output_dir, 'modqsm');
if ~exist(modqsm_dir, 'dir')
    mkdir(modqsm_dir);
    fprintf('batchSimplifyTrees: created %s\n', modqsm_dir);
end

% ---- pre-allocate results -----------------------------------------------
empty  = struct('tree_name','','angle',0,'mat_path','','n_cyl_orig',0, ...
                'n_cyl_simplified',0,'reduction_pct',0,'success',false,'error_msg','');
results = repmat(empty, nTotal, 1);
ri      = 0;   % results index

fprintf('\n=== Batch simplification: %d file(s) × %d angle(s) ===\n', nFiles, nAngles);
fprintf('Angles: %s degrees\n\n', num2str(angle_thresholds));

% ---- main loop ----------------------------------------------------------
for fi = 1:nFiles
    mat_path = paths{fi};
    [~, fname, ~] = fileparts(mat_path);

    % Derive tree name: strip trailing '_qsm'
    tree_name = regexprep(fname, '_qsm$', '');

    fprintf('[%d/%d] Loading: %s\n', fi, nFiles, fname);
    try
        data = load(mat_path, 'qsm');
        qsm  = data.qsm;
    catch ME
        % If load fails, mark all angle results as failed
        for ai = 1:nAngles
            ri = ri + 1;
            results(ri).tree_name  = tree_name;
            results(ri).angle      = angle_thresholds(ai);
            results(ri).success    = false;
            results(ri).error_msg  = ['Load failed: ', ME.message];
        end
        warning('batchSimplifyTrees:loadFail', 'Could not load %s: %s', mat_path, ME.message);
        continue
    end

    % Loop over angle thresholds
    for ai = 1:nAngles
        ri    = ri + 1;
        angle = angle_thresholds(ai);

        results(ri).tree_name = tree_name;
        results(ri).angle     = angle;

        fprintf('  angle=%3d°  ...', angle);
        try
            modqsm = simplifyQSM(qsm, angle, output_dir, tree_name, max_order);

            n_orig = qsm.treedata.num_cylinders;
            n_simp = modqsm.treedata.num_cylinders_simplified;
            pct    = 100 * (1 - n_simp/n_orig);

            % Determine saved path
            fname_out = sprintf('%s_modqsm_%ddeg.mat', tree_name, round(angle));
            results(ri).mat_path          = fullfile(modqsm_dir, fname_out);
            results(ri).n_cyl_orig        = n_orig;
            results(ri).n_cyl_simplified  = n_simp;
            results(ri).reduction_pct     = pct;
            results(ri).success           = true;

            fprintf('  %d → %d cylinders  (%.1f%% reduction)\n', n_orig, n_simp, pct);
        catch ME
            results(ri).success   = false;
            results(ri).error_msg = ME.message;
            fprintf('  FAILED: %s\n', ME.message);
        end
    end
end

% ---- summary ------------------------------------------------------------
n_ok   = sum([results.success]);
fprintf('\nbatchSimplifyTrees: %d/%d jobs succeeded\n', n_ok, nTotal);
if n_ok < nTotal
    fprintf('  %d failed — see results(i).error_msg for details\n', nTotal - n_ok);
end
end
