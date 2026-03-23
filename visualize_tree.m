%% Allometric Tree Visualizer
%
% Loads a converted .mat file and plots the tree.
% Supports both original QSM files (output/qsm/) and
% simplified ModQSM files (output/modqsm/).
%
% Run  main_demo.m  first to generate the .mat files.
%
% HOW TO USE
% ----------
%   1. Run main_demo.m  (converts trees + generates simplified versions)
%   2. Set DATA_TYPE, TREE_IDX, and other settings below
%   3. Run this script
%
% DATA TYPE
%   'qsm'    - full original QSM from output/qsm/   (output of main_demo Step 1)
%   'modqsm' - simplified QSM from output/modqsm/   (output of main_demo Step 2)
%              When using 'modqsm', set ANGLE_DEG to pick which simplification.
%
% COLOR OPTIONS  (set COLOR_BY below)
%   'wood'        - dark bark on trunk, light tan on twigs  (default)
%   'branchorder' - parula colourmap; higher order = yellow
%   'radius'      - copper colourmap; thicker = warm
%   'moisture'    - cool colourmap; wetter wood = cyan  (qsm only)
%   'uniform'     - solid forest green
%
% FAST MODE
%   Set FAST_MODE = true for a quick single-line-width preview.
%   Useful for very large trees (> 5000 cylinders).

%% --- USER SETTINGS (change these) -----------------------------------

DATA_TYPE = 'modqsm';    % 'qsm'  → original  |  'modqsm' → simplified
TREE_IDX  = 1;        % which tree to plot (see list printed below)
ANGLE_DEG = 20;       % angle used during simplification (modqsm only)
COLOR_BY  = 'wood';   % 'wood' | 'branchorder' | 'radius' | 'moisture' | 'uniform'
FAST_MODE = false;    % true = fast single-pass preview; false = tapered detail

%% --- end of user settings -------------------------------------------

clearvars -except DATA_TYPE TREE_IDX ANGLE_DEG COLOR_BY FAST_MODE;
close all; clc;

addpath(fullfile(pwd, 'src'));

output_dir = fullfile(pwd, 'output');

%% Determine subfolder and file pattern based on DATA_TYPE
switch lower(DATA_TYPE)
    case 'qsm'
        search_dir  = fullfile(output_dir, 'qsm');
        pat         = '*_qsm.mat';
        load_var    = 'qsm';
        type_label  = 'QSM';

    case 'modqsm'
        search_dir  = fullfile(output_dir, 'modqsm');
        pat         = sprintf('*_modqsm_%ddeg.mat', ANGLE_DEG);
        load_var    = 'modqsm';
        type_label  = sprintf('ModQSM  (%d°)', ANGLE_DEG);

    otherwise
        error('DATA_TYPE must be ''qsm'' or ''modqsm''.  Got: ''%s''', DATA_TYPE);
end

%% List available files
mat_info = dir(fullfile(search_dir, pat));

if isempty(mat_info)
    if strcmpi(DATA_TYPE, 'modqsm')
        fprintf('No modqsm files found for angle=%d° in:  %s\n', ANGLE_DEG, search_dir);
        fprintf('Check that main_demo.m was run with ANGLE_THRESHOLDS containing %d.\n', ANGLE_DEG);
    else
        fprintf('No QSM .mat files found in:  %s\n', search_dir);
        fprintf('Run main_demo.m first.\n');
    end
    return
end

fprintf('Available trees  [%s]:\n', type_label);
for k = 1:numel(mat_info)
    fprintf('  [%d] %s\n', k, mat_info(k).name);
end
fprintf('\n');

%% Validate selection
if TREE_IDX < 1 || TREE_IDX > numel(mat_info)
    error('TREE_IDX = %d is out of range (1 ... %d).  Update it at the top of this script.', ...
        TREE_IDX, numel(mat_info));
end

%% Load selected tree
mat_path  = fullfile(mat_info(TREE_IDX).folder, mat_info(TREE_IDX).name);
tree_name = mat_info(TREE_IDX).name;
tree_name = regexprep(tree_name, '\.mat$', '');   % strip extension

fprintf('Loading  %s  ...\n', mat_info(TREE_IDX).name);
data = load(mat_path, load_var);
qsm  = data.(load_var);   % works for both 'qsm' and 'modqsm'

%% Print summary
td = qsm.treedata;
fprintf('  Data type    : %s\n', type_label);
fprintf('  Height       : %.2f m\n', td.height);
fprintf('  DBH          : %.4f m\n', td.dbh);

if strcmpi(DATA_TYPE, 'modqsm')
    fprintf('  Cylinders    : %d  (simplified from %d, %.1f%% reduction)\n', ...
        td.num_cylinders_simplified, td.num_cylinders_orig, ...
        100*(1 - td.num_cylinders_simplified/td.num_cylinders_orig));
    fprintf('  Angle thresh : %.0f degrees\n', td.angle_threshold);
else
    fprintf('  Cylinders    : %d\n', td.num_cylinders);
    fprintf('  Max BranchOrder: %d\n', max(qsm.cylinder.BranchOrder));
    if isfield(td, 'scene_origin')
        fprintf('  Scene origin : [%.2f  %.2f  %.2f]\n', td.scene_origin);
    end
end

fprintf('\nRendering ... (set FAST_MODE=true for quick preview)\n');

%% Plot
fig_title = sprintf('%s  [%s]', tree_name, type_label);

plotAlloTree(qsm, ...
    'ColorBy',      COLOR_BY, ...
    'FigureTitle',  fig_title, ...
    'MaxLineWidth', 8, ...
    'MinLineWidth', 0.3, ...
    'FastMode',     FAST_MODE);

fprintf('Done.\n');
