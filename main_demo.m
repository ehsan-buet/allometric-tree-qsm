%% Allometric Tree  →  QSM Batch Converter + Simplifier
%
% DROP any number of allometric tree .txt files into the  data/  folder,
% then run this script.  For each .txt file it will:
%   (1) Read the cylinder file and convert to QSM format  → saved in  output/qsm/
%   (2) Simplify the QSM at each requested angle threshold → saved in  output/modqsm/
%
% HOW TO USE
% ----------
%   1. Copy one or more tree .txt files into  data/
%   2. Adjust the USER SETTINGS section below (angles, max branch order)
%   3. Run this script  (F5, or "Run" in the Live Editor)
%   4. To visualise any tree, run  visualize_tree.m
%
% OUTPUT FOLDER STRUCTURE
% -----------------------
%   output/
%     qsm/        <- original QSM .mat files  (*_qsm.mat)
%     modqsm/     <- simplified QSM .mat files (*_modqsm_<N>deg.mat)
%
% No plots are produced here — conversion can be slow for large trees.

%% ========================================================================
%% USER SETTINGS — edit this section
%% ========================================================================

% Angle thresholds for QSM simplification [degrees].
% Each value produces a separate modqsm file in output/modqsm/.
% Larger angle = more aggressive merging = fewer cylinders.
%   10°  — conservative; preserves most curvature
%   20°  — balanced (recommended default)
%   30°  — aggressive; best for coarse structural analysis
ANGLE_THRESHOLDS = [10, 20, 30];

% Maximum branch order to retain in the simplified QSM.
% Set to Inf to keep ALL branch orders.
% Example: MAX_BRANCH_ORDER = 3 keeps only trunk + 3 levels of branches.
MAX_BRANCH_ORDER = Inf;

%% ========================================================================
%% END OF USER SETTINGS
%% ========================================================================

clearvars -except ANGLE_THRESHOLDS MAX_BRANCH_ORDER; clc;

addpath(fullfile(pwd, 'src'));

data_dir   = fullfile(pwd, 'data');
output_dir = fullfile(pwd, 'output');

%% 1  Discover .txt files in data/
txt_info = dir(fullfile(data_dir, '*.txt'));

if isempty(txt_info)
    fprintf('No .txt files found in:  %s\n', data_dir);
    fprintf('Add tree files and re-run.\n');
    return
end

fprintf('Found %d tree file(s) in data/:\n', numel(txt_info));
for k = 1:numel(txt_info)
    fprintf('  [%d] %s  (%.1f MB)\n', k, txt_info(k).name, txt_info(k).bytes/1e6);
end
fprintf('\n');

%% 2  Convert all .txt files → QSM  (saved to output/qsm/)
fprintf('=== Step 1: Converting .txt → QSM ===\n');
file_paths   = fullfile({txt_info.folder}, {txt_info.name});
conv_results = batchConvertTrees(file_paths, output_dir);

%% 3  Conversion summary table
fprintf('\n=== Conversion summary ===\n');
fprintf('%-35s  %10s  %8s  %8s  %8s\n', 'File', 'Cylinders', 'Height', 'DBH', 'Status');
fprintf('%s\n', repmat('-', 1, 78));

for i = 1:numel(conv_results)
    if conv_results(i).success
        d  = load(conv_results(i).mat_path, 'qsm');
        td = d.qsm.treedata;
        fprintf('%-35s  %10d  %8.2f  %8.4f  OK\n', ...
            txt_info(i).name, td.num_cylinders, td.height, td.dbh);
    else
        fprintf('%-35s  %10s  %8s  %8s  FAILED\n', ...
            txt_info(i).name, '-', '-', '-');
        fprintf('  Error: %s\n', conv_results(i).error_msg);
    end
end

%% 4  Simplify QSMs at each angle  (saved to output/modqsm/)
fprintf('\n=== Step 2: Simplifying QSMs ===\n');
fprintf('Angle thresholds: %s degrees\n', num2str(ANGLE_THRESHOLDS));
if isfinite(MAX_BRANCH_ORDER)
    fprintf('Max branch order : %d\n', MAX_BRANCH_ORDER);
else
    fprintf('Max branch order : all\n');
end
fprintf('\n');

simp_results = batchSimplifyTrees(conv_results, output_dir, ANGLE_THRESHOLDS, MAX_BRANCH_ORDER);

%% 5  Simplification summary table
fprintf('\n=== Simplification summary ===\n');
fprintf('%-30s  %6s  %8s  %8s  %8s\n', 'Tree', 'Angle', 'Orig', 'Simpl', 'Reduction');
fprintf('%s\n', repmat('-', 1, 70));

for i = 1:numel(simp_results)
    r = simp_results(i);
    if r.success
        fprintf('%-30s  %4d°  %8d  %8d  %7.1f%%\n', ...
            r.tree_name, r.angle, r.n_cyl_orig, r.n_cyl_simplified, r.reduction_pct);
    else
        fprintf('%-30s  %4d°  %8s  %8s  FAILED\n', r.tree_name, r.angle, '-', '-');
    end
end

fprintf('\nDone.\n');
fprintf('  QSM files    : output/qsm/\n');
fprintf('  ModQSM files : output/modqsm/\n');
fprintf('Run  visualize_tree.m  to plot any tree.\n');
