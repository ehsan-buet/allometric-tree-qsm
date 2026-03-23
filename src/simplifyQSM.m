function modqsm = simplifyQSM(qsm, angle_threshold, output_dir, tree_name, max_order)
% SIMPLIFYQSM  Merge near-collinear cylinders in a QSM to reduce complexity.
%
% Adapted from apply_Simplification (modqsm toolbox).  Unlike the original,
% this function starts directly from an existing QSM struct — no PLY point
% cloud or format conversion is needed.
%
% HOW IT WORKS
% ------------
% 1. Compute the 'extension' for each cylinder (child with the most-similar
%    axis direction — the same-branch continuation).
% 2. Reorder cylinders in DFS branch-first order so that within each branch
%    the extension always points to the immediately following index.
%    This satisfies the sequential-scan assumption inside unify_cylinders_loop.
% 3. Call unify_cylinders_loop (unchanged from modqsm toolbox): merges
%    consecutive collinear cylinders whose axis angle is below angle_threshold
%    into one cylinder with volume-equivalent radius.
% 4. Filter zero-length residuals.
% 5. Optionally cap by maximum branch order.
% 6. Save to output_dir/modqsm/ as a .mat file.
%
% NOTE: unify_cylinders_loop and combined_cylinders_loop are used exactly
%       as-is from the modqsm toolbox — no algorithmic changes.
%
% Syntax:
%   modqsm = simplifyQSM(qsm, angle_threshold)
%   modqsm = simplifyQSM(qsm, angle_threshold, output_dir, tree_name)
%   modqsm = simplifyQSM(qsm, angle_threshold, output_dir, tree_name, max_order)
%
% Inputs:
%   qsm             - QSM struct (output of alloTreeToQSM)
%   angle_threshold - scalar [degrees]. Consecutive cylinders whose axis
%                     deviates less than this are merged.  Typical: 10–30°.
%   output_dir      - (optional) root output folder; modqsm files saved to
%                     <output_dir>/modqsm/.  Omit or [] to skip saving.
%   tree_name       - (optional) stem for the saved filename.
%   max_order       - (optional) maximum BranchOrder to keep (default = Inf).
%
% Output:
%   modqsm - struct with fields:
%     .cylinder   - struct matching unified_cylinders from unify_cylinders_loop
%                   plus stub fields for plotAlloTree compatibility:
%                   start_radius, end_radius (= radius), moisture (zeros)
%     .treedata   - same as input qsm.treedata plus simplification metadata
%
% Saved .mat variable: 'modqsm'
% Filename: <output_dir>/modqsm/<tree_name>_modqsm_<angle>deg.mat
%
% See also: batchSimplifyTrees, computeExtension, plotAlloTree

% ---- defaults -----------------------------------------------------------
if nargin < 3; output_dir = []; end
if nargin < 4; tree_name  = 'tree'; end
if nargin < 5; max_order  = Inf; end

cyl = qsm.cylinder;
N   = numel(cyl.radius);

fprintf('simplifyQSM: %d cylinders, angle=%.1f°', N, angle_threshold);
if isfinite(max_order)
    fprintf(', max_order=%d', max_order);
end
fprintf('\n');

% ---- 1. Compute extension field -----------------------------------------
extension = computeExtension(cyl.parent, cyl.axis);   % Nx1 double

% ---- 2. DFS reorder: extension(i) → i+1 in the new index space ----------
[cyl_feed, ext_reordered] = localDFSReorder(cyl, extension);

% Attach the reordered extension to the feed struct so unify_cylinders_loop
% can follow the branch chains (it reads cylinders.extension internally).
cyl_feed.extension = ext_reordered;   % Nx1 double

% ---- 3. Call unify_cylinders_loop (unchanged from modqsm toolbox) --------
unified = unify_cylinders_loop(cyl_feed, angle_threshold);

% ---- 3b. Normalise dimensions -------------------------------------------
% combined_cylinders_loop grows scalar fields (radius, length, BranchOrder)
% via indexed assignment from [] which produces 1×M ROW vectors.
% start / end / axis are grown with (position,:) assignment → M×3 matrices.
% Convert all 1-D row vectors to column vectors so filtering and plotting
% work correctly (plotAlloTree expects Nx1 for length/radius fields).
unified = localNormalizeDims(unified);

% ---- 4. Remove zero-length residuals ------------------------------------
valid = unified.length ~= 0;
unified = localFilterFields(unified, valid, numel(unified.radius));

% ---- 5. Optional branch-order cap ---------------------------------------
if isfinite(max_order)
    keep = unified.BranchOrder <= max_order;
    unified = localFilterFields(unified, keep, numel(unified.radius));
end

M = numel(unified.radius);
fprintf('simplifyQSM: reduced to %d cylinders (%.1f%% of original)\n', ...
    M, 100*M/N);

% ---- 6. Add stub fields for plotAlloTree compatibility ------------------
% (modqsm cylinders have a single combined radius — no separate start/end)
unified.start_radius = unified.radius;
unified.end_radius   = unified.radius;
unified.moisture     = zeros(M, 1);

% ---- 7. Assemble modqsm struct ------------------------------------------
modqsm.cylinder = unified;

td = qsm.treedata;
td.num_cylinders_orig        = N;
td.num_cylinders_simplified  = M;
td.angle_threshold           = angle_threshold;
td.max_order                 = max_order;
modqsm.treedata = td;

% ---- 8. Save (optional) -------------------------------------------------
if ~isempty(output_dir)
    save_dir = fullfile(output_dir, 'modqsm');
    if ~exist(save_dir, 'dir')
        mkdir(save_dir);
    end
    filename  = sprintf('%s_modqsm_%ddeg.mat', tree_name, round(angle_threshold));
    full_path = fullfile(save_dir, filename);
    save(full_path, 'modqsm', '-v7.3');
    fprintf('simplifyQSM: saved -> %s\n', full_path);
end
end

% =========================================================================
% LOCAL: DFS reorder so extension(i) = i+1 (or 0) in new index space
% =========================================================================
function [cyl_out, ext_out] = localDFSReorder(cyl, extension)
% Reorder the cylinder struct fields so that within every branch the
% extension cylinder immediately follows the current one (new index = i+1).
% unify_cylinders_loop relies on this sequential property.
%
% Algorithm: depth-first search pushing the extension child LAST onto the
% stack (LIFO) → it is popped first → placed at position i+1.
% All other children are pushed first (processed after this branch).
% Unvisited cylinders (orphans / multiple roots) are appended at the end.

N      = numel(cyl.radius);
parent = double(cyl.parent);   % ensure double

% ---- build children list ------------------------------------------------
children = cell(N, 1);
for i = 1:N
    p = parent(i);
    if p >= 1 && p <= N
        children{p}(end+1) = i;
    end
end

% ---- DFS from every root (parent == 0) ----------------------------------
new_order  = zeros(N, 1);   % double, filled during DFS
idx        = 0;
visited    = false(N, 1);

% All cylinders with no parent are potential starting points
roots = find(parent == 0);
if isempty(roots)
    roots = 1;   % fallback: treat cylinder 1 as root
end

stack = roots(:)';   % row vector of starting indices

while ~isempty(stack)
    cur        = stack(end);
    stack(end) = [];

    if visited(cur)
        continue            % already processed (can happen with multi-root)
    end
    visited(cur) = true;
    idx           = idx + 1;
    new_order(idx) = cur;

    ext  = extension(cur);   % double scalar (0 if leaf)
    kids = children{cur};    % double row vector

    % Push non-extension children FIRST (will be processed later)
    if ~isempty(kids)
        non_ext = kids(kids ~= ext);
        if ~isempty(non_ext)
            stack = [stack, non_ext];   %#ok<AGROW>
        end
    end

    % Push extension LAST (LIFO → popped next → placed at idx+1)
    if ext > 0
        stack = [stack, ext];           %#ok<AGROW>
    end
end

% ---- append any unvisited cylinders (orphans / disconnected) -----------
unvisited = find(~visited)';
if ~isempty(unvisited)
    n_extra = numel(unvisited);
    new_order(idx+1 : idx+n_extra) = unvisited;
    idx = idx + n_extra;
    fprintf('simplifyQSM (DFS): %d orphan cylinder(s) appended at end\n', n_extra);
end

new_order = new_order(1:idx);   % trim (should equal N)

% ---- reorder every field in cyl by new_order ---------------------------
cyl_out = cyl;
fields  = fieldnames(cyl);
for f = 1:numel(fields)
    v = cyl.(fields{f});
    if size(v, 1) == N        % only reorder Nx? arrays
        cyl_out.(fields{f}) = v(new_order, :);
    end
end

% ---- compute extension in the new index space --------------------------
% By DFS-extension-first construction: if old cylinder at new_order(i) had
% an extension, that extension lands at position i+1 in new_order.
% We validate this directly: only keep extension(i) = i+1.
% Orphaned or out-of-order extensions are severed (set to 0) so that
% unify_cylinders_loop never jumps backwards in the sequential scan.
old_to_new            = zeros(N, 1);
old_to_new(new_order) = (1:numel(new_order))';

ext_out = zeros(N, 1);
for i = 1:N
    old_idx = new_order(i);
    old_ext = extension(old_idx);
    if old_ext > 0
        new_ext_pos = old_to_new(old_ext);
        % Accept only if it maps to the immediately next position (i+1).
        % Any other mapping (orphan, already-visited) is severed to 0.
        if new_ext_pos == i + 1
            ext_out(i) = new_ext_pos;
        end
    end
end
end

% =========================================================================
% LOCAL: Normalise row-vector fields to column vectors
% =========================================================================
function s = localNormalizeDims(s)
% combined_cylinders_loop grows scalar fields (radius, length, BranchOrder)
% as 1×M row vectors via indexed assignment on [].  Transpose them to M×1
% column vectors so they match the Nx1 convention used by the rest of the
% pipeline (plotAlloTree, localFilterFields, etc.).
fields = fieldnames(s);
for f = 1:numel(fields)
    v = s.(fields{f});
    % Only transpose 1-D row vectors (not empty [] or multi-row matrices)
    if isnumeric(v) && isrow(v) && numel(v) > 1
        s.(fields{f}) = v(:);   % 1×M  →  M×1
    end
end
end

% =========================================================================
% LOCAL: Filter struct fields by logical mask (only Mx? arrays)
% =========================================================================
function s_out = localFilterFields(s, mask, expected_rows)
s_out  = s;
fields = fieldnames(s);
for f = 1:numel(fields)
    v = s.(fields{f});
    if size(v, 1) == expected_rows
        s_out.(fields{f}) = v(mask, :);
    end
end
end
