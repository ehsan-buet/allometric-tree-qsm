function tree = readAlloTree(filepath)
% READALLOTREE  Read an allometric tree cylinder file (.txt format).
%
% Parses the hierarchical cylinder description used by physics-based tree
% generators (e.g. DIRSIG-style allometric models).  Every cylinder in the
% file is one branch segment; together they form a complete tree structure.
%
% File format overview
% --------------------
%   Header  (7 lines) : tree-level scalars
%   Cylinder blocks   : repeated (1 blank separator + 39 data lines) each
%
% Each cylinder block contains:
%   - Topology  : ID, Parent id
%   - Geometry  : Length, Start/End Radius, Start Location (x,y,z),
%                 Start Direction (x,y,z unit vector)
%   - Curvature : Trop. factor/coeff, Gamma, Lamdacx/y, Phicx/t/x/y
%   - EM props  : Moisture, Permittivity (4 values)
%   - Tropism   : Tropism Direction (x,y,z)
%
% NOTE on negative radii: some cylinders carry negative Start/End Radius
% values as a sign artifact from the generator.  This function applies
% abs() so all returned radii are non-negative.
%
% Syntax:
%   tree = readAlloTree(filepath)
%
% Input:
%   filepath - full path to the .txt tree file
%
% Output:
%   tree - struct with fields:
%     .header        - struct  (height, crown_radius, dbh, cdepth1, cdepth2)
%     .n_cyl         - int     number of cylinders
%     .id            - Nx1    original cylinder IDs (from file)
%     .parent_id     - Nx1    parent cylinder ID (0 = root / no parent)
%     .length        - Nx1    cylinder lengths [m]
%     .start_radius  - Nx1    start radii [m]  (abs values)
%     .end_radius    - Nx1    end radii   [m]  (abs values)
%     .radius        - Nx1    mean radius [m]  = (start_r + end_r) / 2
%     .start         - Nx3    start point [x y z] [m]
%     .axis          - Nx3    unit direction vector [x y z]
%     .trop_dir      - Nx3    tropism direction [x y z]
%     .trop_factor   - Nx1    tropism factor
%     .trop_coeff    - Nx1    tropism coefficient
%     .gamma         - Nx1    curvature scaling parameter
%     .lamdacx       - Nx1    curvature wavelength x
%     .lamdacy       - Nx1    curvature wavelength y
%     .moisture      - Nx1    fractional moisture content
%     .permittivity  - Nx4    effective dielectric permittivity
%                             [eps_hh_re, eps_hh_im, eps_vv_re, eps_vv_im]
%     .phicx         - Nx1    curvature random angle cx
%     .phict         - Nx1    curvature random angle ct  (labelled Phict in file)
%     .phix          - Nx1    curvature random angle x
%     .phiy          - Nx1    curvature random angle y
%
% Example:
%   tree = readAlloTree('data/tree_1.txt');
%   fprintf('Loaded %d cylinders.  DBH = %.3f m\n', tree.n_cyl, tree.header.dbh);
%
% See also: alloTreeToQSM, plotAlloTree, batchConvertTrees

% ---- open file ----------------------------------------------------------
fid = fopen(filepath, 'r');
if fid < 0
    error('readAlloTree:fileNotFound', 'Cannot open: %s', filepath);
end

% ---- pass 1 : count cylinders by scanning for "ID = " lines ------------
% (faster and more robust than counting fixed-width blocks)
parseTreeHeader(fid);   % advance past the 7-line header
nCyl = 0;
while true
    tline = fgetl(fid);
    if ~ischar(tline)
        break;               % EOF
    end
    % Each block starts with a blank separator line, then "ID = <n>"
    % We count lines that begin with "ID" (case-sensitive, no "Parent")
    if ~isempty(regexp(tline, '^\s*ID\s*=', 'once'))
        nCyl = nCyl + 1;
    end
end
fclose(fid);

if nCyl == 0
    error('readAlloTree:noData', 'No cylinder blocks found in: %s', filepath);
end

% ---- pre-allocate -------------------------------------------------------
id_a      = zeros(nCyl, 1);
parent_a  = zeros(nCyl, 1);
len_a     = zeros(nCyl, 1);
sr_a      = zeros(nCyl, 1);
er_a      = zeros(nCyl, 1);
tf_a      = zeros(nCyl, 1);
tc_a      = zeros(nCyl, 1);
gamma_a   = zeros(nCyl, 1);
lcx_a     = zeros(nCyl, 1);
lcy_a     = zeros(nCyl, 1);
moist_a   = zeros(nCyl, 1);
perm_a    = zeros(nCyl, 4);
phicx_a   = zeros(nCyl, 1);
phict_a   = zeros(nCyl, 1);
phix_a    = zeros(nCyl, 1);
phiy_a    = zeros(nCyl, 1);
start_a   = zeros(nCyl, 3);
axis_a    = zeros(nCyl, 3);
trop_a    = zeros(nCyl, 3);

% ---- pass 2 : parse every cylinder block --------------------------------
% Block layout (40 lines total per cylinder):
%  [0]  blank separator
%  [1]  ID =
%  [2]  Parent id =
%  [3]  Next =          (skip – memory pointer)
%  [4]  Prev =          (skip – memory pointer)
%  [5]  Length =
%  [6]  Start Radius =
%  [7]  End Radius =
%  [8]  Trop. factor =
%  [9]  Trop. coeff =
%  [10] Gamma =
%  [11] Lamdacx =
%  [12] Lamdacy =
%  [13] Moisture =
%  [14] Permittivity =  (4 values on one line)
%  [15] Phicx =
%  [16] Phict =
%  [17] Phix =
%  [18] Phiy =
%  [19] "Start Location"  (section header)
%  [20] x =
%  [21] y =
%  [22] z =
%  [23] r =             (skip – polar)
%  [24] theta =         (skip – polar)
%  [25] phi =           (skip – polar)
%  [26] "Start Direction" (section header)
%  [27] x =
%  [28] y =
%  [29] z =
%  [30] r =             (skip)
%  [31] theta =         (skip)
%  [32] phi =           (skip)
%  [33] "Trop. Direction" (section header)
%  [34] x =
%  [35] y =
%  [36] z =
%  [37] r =             (skip)
%  [38] theta =         (skip)
%  [39] phi =           (skip)

fid = fopen(filepath, 'r');
parseTreeHeader(fid);   % advance past header (return value ignored on 2nd use)

for i = 1:nCyl
    fgetl(fid);                                          % [0]  blank separator
    id_a(i)     = parseLineValue(fgetl(fid));            % [1]  ID
    parent_a(i) = parseLineValue(fgetl(fid));            % [2]  Parent id
    fgetl(fid);                                          % [3]  Next  (skip)
    fgetl(fid);                                          % [4]  Prev  (skip)
    len_a(i)    = parseLineValue(fgetl(fid));            % [5]  Length
    sr_a(i)     = parseLineValue(fgetl(fid));            % [6]  Start Radius
    er_a(i)     = parseLineValue(fgetl(fid));            % [7]  End Radius
    tf_a(i)     = parseLineValue(fgetl(fid));            % [8]  Trop. factor
    tc_a(i)     = parseLineValue(fgetl(fid));            % [9]  Trop. coeff
    gamma_a(i)  = parseLineValue(fgetl(fid));            % [10] Gamma
    lcx_a(i)    = parseLineValue(fgetl(fid));            % [11] Lamdacx
    lcy_a(i)    = parseLineValue(fgetl(fid));            % [12] Lamdacy
    moist_a(i)  = parseLineValue(fgetl(fid));            % [13] Moisture
    perm_a(i,:) = parsePermittivity(fgetl(fid));         % [14] Permittivity (4 vals)
    phicx_a(i)  = parseLineValue(fgetl(fid));            % [15] Phicx
    phict_a(i)  = parseLineValue(fgetl(fid));            % [16] Phict
    phix_a(i)   = parseLineValue(fgetl(fid));            % [17] Phix
    phiy_a(i)   = parseLineValue(fgetl(fid));            % [18] Phiy

    fgetl(fid);                                          % [19] "Start Location" header
    start_a(i,1) = parseLineValue(fgetl(fid));           % [20] x
    start_a(i,2) = parseLineValue(fgetl(fid));           % [21] y
    start_a(i,3) = parseLineValue(fgetl(fid));           % [22] z
    fgetl(fid); fgetl(fid); fgetl(fid);                  % [23-25] r, theta, phi (skip)

    fgetl(fid);                                          % [26] "Start Direction" header
    axis_a(i,1) = parseLineValue(fgetl(fid));            % [27] x
    axis_a(i,2) = parseLineValue(fgetl(fid));            % [28] y
    axis_a(i,3) = parseLineValue(fgetl(fid));            % [29] z
    fgetl(fid); fgetl(fid); fgetl(fid);                  % [30-32] r, theta, phi (skip)

    fgetl(fid);                                          % [33] "Trop. Direction" header
    trop_a(i,1) = parseLineValue(fgetl(fid));            % [34] x
    trop_a(i,2) = parseLineValue(fgetl(fid));            % [35] y
    trop_a(i,3) = parseLineValue(fgetl(fid));            % [36] z
    fgetl(fid); fgetl(fid); fgetl(fid);                  % [37-39] r, theta, phi (skip)
end
fclose(fid);

% ---- post-process -------------------------------------------------------

% Correct negative radii (sign artifact from the generator)
sr_a = abs(sr_a);
er_a = abs(er_a);

% Normalise axis vectors (they should already be unit vectors, but enforce it)
norms = sqrt(sum(axis_a .^ 2, 2));
bad   = norms < eps;
if any(bad)
    warning('readAlloTree:zeroAxis', ...
        '%d cylinders have a near-zero axis vector; direction set to [0 0 1].', ...
        sum(bad));
    axis_a(bad, :) = repmat([0 0 1], sum(bad), 1);
    norms(bad) = 1;
end
axis_a = axis_a ./ norms;

% ---- assemble output struct ---------------------------------------------
tree.header        = parseTreeHeader_struct(filepath);  % re-read header into struct
tree.n_cyl         = nCyl;
tree.id            = id_a;
tree.parent_id     = parent_a;
tree.length        = len_a;
tree.start_radius  = sr_a;
tree.end_radius    = er_a;
tree.radius        = (sr_a + er_a) / 2;
tree.start         = start_a;
tree.axis          = axis_a;
tree.trop_dir      = trop_a;
tree.trop_factor   = tf_a;
tree.trop_coeff    = tc_a;
tree.gamma         = gamma_a;
tree.lamdacx       = lcx_a;
tree.lamdacy       = lcy_a;
tree.moisture      = moist_a;
tree.permittivity  = perm_a;
tree.phicx         = phicx_a;
tree.phict         = phict_a;
tree.phix          = phix_a;
tree.phiy          = phiy_a;

fprintf('readAlloTree: loaded %d cylinders from %s\n', nCyl, filepath);
end

% -------------------------------------------------------------------------
function header = parseTreeHeader_struct(filepath)
% Re-open to harvest the header struct (avoids passing it out-of-band
% between the two file passes above).
fid = fopen(filepath, 'r');
header = parseTreeHeader(fid);
fclose(fid);
end
