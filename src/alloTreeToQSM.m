function qsm = alloTreeToQSM(tree)
% ALLOTREETOQSM  Convert an allometric tree struct to TreeQSM-style format.
%
% Reads the output of readAlloTree and produces a struct whose .cylinder
% field is compatible with TreeQSM conventions (Raumonen et al., 2013).
%
% Key conversions performed
% -------------------------
%  1. Parent index    : the raw file stores a parent *ID* (the ID value of
%                       the parent cylinder).  TreeQSM expects a 1-based
%                       *index* into the cylinder arrays.  ismember() is
%                       used for efficient O(N log N) conversion.
%                       Roots (parent_id == 0) receive parent = 0.
%  2. End points      : computed as  start + axis * length  (element-wise).
%  3. Branch order    : computed via BFS graph-depth from the root cylinder
%                       (see computeBranchOrder).
%  4. Coordinate centring: the root cylinder's start point is subtracted
%                       from all start and end points so the trunk base is
%                       at the origin (0, 0, 0).  Raw scene offsets (e.g.
%                       X=48, Y=-60 for tree_1) are removed.
%
% Syntax:
%   qsm = alloTreeToQSM(tree)
%
% Input:
%   tree - struct returned by readAlloTree
%
% Output:
%   qsm  - struct with fields:
%
%     .cylinder.radius        Nx1  mean cylinder radius [m]
%     .cylinder.start_radius  Nx1  start radius [m]
%     .cylinder.end_radius    Nx1  end radius [m]
%     .cylinder.length        Nx1  cylinder length [m]
%     .cylinder.start         Nx3  start point [x y z] [m]
%     .cylinder.axis          Nx3  unit direction vector [x y z]
%     .cylinder.end           Nx3  end point [x y z] [m]
%     .cylinder.parent        Nx1  1-based parent index (0 = root)
%     .cylinder.id            Nx1  original IDs from file
%     .cylinder.BranchOrder   Nx1  graph depth from root (0 = root)
%     .cylinder.moisture      Nx1  fractional moisture content
%     .cylinder.permittivity  Nx4  dielectric permittivity
%     .cylinder.trop_dir      Nx3  tropism direction [x y z]
%
%     .treedata.height        scalar [m]
%     .treedata.crown_radius  scalar [m]
%     .treedata.dbh           scalar [m]
%     .treedata.num_cylinders scalar
%
% Example:
%   tree = readAlloTree('data/tree_1.txt');
%   qsm  = alloTreeToQSM(tree);
%   plotAlloTree(qsm);
%
% See also: readAlloTree, computeBranchOrder, plotAlloTree

N = tree.n_cyl;

% ---- 1. Convert parent ID (file value) → parent INDEX (1-based) ---------
% ismember returns 0 for "not found", which is exactly what we want for the
% root cylinder (whose parent_id == 0 will not appear in tree.id).
[~, parent_idx] = ismember(tree.parent_id, tree.id);

% Warn if any non-zero parent_id was not found (orphaned cylinders)
orphans = (tree.parent_id ~= 0) & (parent_idx == 0);
if any(orphans)
    warning('alloTreeToQSM:orphan', ...
        '%d cylinders have a parent_id not found in the ID list; treated as roots.', ...
        sum(orphans));
end

% ---- 2. Compute end points -----------------------------------------------
end_pts = tree.start + (tree.axis .* tree.length);   % Nx3

% ---- 3. Branch order (BFS graph depth from root) -------------------------
branch_order = computeBranchOrder(parent_idx);

% ---- 4. Centre coordinates at root (trunk base = origin) ----------------
% The raw file positions trees within a larger scene (e.g. X=48, Y=-60 m).
% Subtract the root cylinder's start point so all coordinates are relative
% to the trunk base.
root_idx  = find(parent_idx == 0, 1);
if isempty(root_idx)
    origin = [0 0 0];
    warning('alloTreeToQSM:noRoot', 'No root found; coordinates not centred.');
else
    origin = tree.start(root_idx, :);   % 1x3
end
start_ctr = tree.start - origin;        % Nx3 — centred
end_ctr   = end_pts    - origin;        % Nx3 — centred

% ---- 5. Assemble QSM struct ----------------------------------------------
cyl = struct();
cyl.radius        = tree.radius;
cyl.start_radius  = tree.start_radius;
cyl.end_radius    = tree.end_radius;
cyl.length        = tree.length;
cyl.start         = start_ctr;
cyl.axis          = tree.axis;
cyl.('end')       = end_ctr;           % 'end' is a MATLAB keyword; use dynamic field
cyl.parent        = parent_idx;
cyl.id            = tree.id;
cyl.BranchOrder   = branch_order;
cyl.moisture      = tree.moisture;
cyl.permittivity  = tree.permittivity;
cyl.trop_dir      = tree.trop_dir;

% ---- 6. Tree-level metadata ---------------------------------------------
td = tree.header;
td.num_cylinders = N;
td.scene_origin  = origin;   % original scene position before centring

qsm.cylinder = cyl;
qsm.treedata = td;

fprintf('alloTreeToQSM: %d cylinders | max branch order = %d | centred at [%.2f %.2f %.2f]\n', ...
    N, max(branch_order), origin(1), origin(2), origin(3));
end
