function results = batchConvertTrees(txt_files, output_dir)
% BATCHCONVERTTREES  Read and convert multiple allometric tree text files.
%
% For each .txt tree file, calls readAlloTree then alloTreeToQSM and saves
% both the raw tree struct and the QSM struct to a .mat file.
%
% Syntax:
%   results = batchConvertTrees(txt_files, output_dir)
%
% Inputs:
%   txt_files  - cell array of file paths to .txt tree files
%                e.g. {'data/tree_1.txt', 'data/tree_2.txt'}
%   output_dir - path to the root output directory.  QSM .mat files are
%                saved to a 'qsm' subfolder inside it, created automatically.
%
% Output:
%   results - struct array (one entry per input file) with fields:
%     .filepath    - source .txt file path
%     .mat_path    - saved .mat file path ('' on failure)
%     .n_cyl       - number of cylinders (0 on failure)
%     .success     - logical; true if conversion completed without error
%     .error_msg   - error message string ('' on success)
%
% Saved variables in each .mat file (in output_dir/qsm/):
%   tree  - raw struct from readAlloTree
%   qsm   - converted struct from alloTreeToQSM
%
% Example:
%   files   = {'data/tree_1.txt', 'data/tree_2.txt'};
%   results = batchConvertTrees(files, 'output');
%   disp({results.mat_path})
%
% See also: readAlloTree, alloTreeToQSM, batchSimplifyTrees

% QSM files always go into output/qsm/
qsm_dir = fullfile(output_dir, 'qsm');
if ~exist(qsm_dir, 'dir')
    mkdir(qsm_dir);
    fprintf('batchConvertTrees: created output directory: %s\n', qsm_dir);
end

n = numel(txt_files);
% Pre-allocate struct array
empty = struct('filepath', '', 'mat_path', '', 'n_cyl', 0, ...
               'success', false, 'error_msg', '');
results = repmat(empty, n, 1);

for i = 1:n
    fp = txt_files{i};
    [~, fname, ~] = fileparts(fp);
    mat_path = fullfile(qsm_dir, [fname, '_qsm.mat']);

    fprintf('[%d/%d] Converting: %s\n', i, n, fp);
    try
        tree = readAlloTree(fp);         %#ok<NASGU>
        qsm  = alloTreeToQSM(tree);     %#ok<NASGU>
        save(mat_path, 'qsm', 'tree');

        results(i).filepath  = fp;
        results(i).mat_path  = mat_path;
        results(i).n_cyl     = qsm.treedata.num_cylinders;
        results(i).success   = true;

        fprintf('  -> saved %d cylinders to: %s\n', ...
            qsm.treedata.num_cylinders, mat_path);
    catch ME
        results(i).filepath  = fp;
        results(i).error_msg = ME.message;
        warning('batchConvertTrees:failed', ...
            'Failed for %s:\n  %s', fp, ME.message);
    end
end

n_ok   = sum([results.success]);
n_fail = n - n_ok;
fprintf('\nbatchConvertTrees: %d/%d files converted successfully', n_ok, n);
if n_fail > 0
    fprintf(' (%d failed)', n_fail);
end
fprintf('\n');
end
