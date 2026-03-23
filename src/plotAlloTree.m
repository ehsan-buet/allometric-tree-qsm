function plotAlloTree(qsm, varargin)
% PLOTALLOTREE  Visualise an allometric QSM tree as 3-D line segments.
%
% Each cylinder is drawn as two straight line segments (start→mid, mid→end)
% so that the start radius drives the line width of the first half and the
% end radius drives the line width of the second half.  This produces a
% visible TAPER from thick trunk base to thin twig tips — matching the
% frustum (truncated-cone) geometry seen in STL renderings — without the
% cost of full 3-D mesh generation.
%
% LINE WIDTH SCALING (min-max normalisation)
% ------------------------------------------
% MATLAB's LineWidth is in typographic points (1 pt ≈ 0.35 mm on screen).
% Cylinder radii are in metres.  A direct conversion would make the trunk
% (~0.5 m) wildly thick, so radii are instead normalised to a user-defined
% point range [MinLineWidth … MaxLineWidth]:
%
%   lw(i) = MinLineWidth + (r(i) - r_min) / (r_max - r_min) × (Max - Min)
%
%   Example (tree_1, radii 0.003 … 0.545 m, Min=0.3, Max=8):
%     Trunk base  r=0.545 → lw = 0.3 + 1.00 × 7.7 = 8.0 pt  (thick)
%     Mid branch  r=0.274 → lw = 0.3 + 0.50 × 7.7 ≈ 4.2 pt
%     Small twig  r=0.003 → lw = 0.3 + 0.00 × 7.7 = 0.3 pt  (thin)
%
% COLOUR OPTIONS
% --------------
%   'wood'        – Dark bark on trunk, light tan on twigs (default).
%                   Brown palette maps via branch order.
%   'branchorder' – Parula colourmap; higher order = yellow.
%   'radius'      – Copper colourmap; thicker = warm.
%   'moisture'    – Cool colourmap; wetter = cyan.
%   'uniform'     – Single forest-green colour.
%
% Syntax:
%   plotAlloTree(qsm)
%   plotAlloTree(qsm, 'ColorBy', 'wood')
%   plotAlloTree(qsm, 'MaxLineWidth', 10, 'MinLineWidth', 0.3)
%   plotAlloTree(qsm, 'FastMode', true)
%
% Name-Value options:
%   'ColorBy'      - colour scheme string (default: 'wood')
%   'MaxLineWidth' - maximum line width in points (default: 8)
%   'MinLineWidth' - minimum line width in points (default: 0.3)
%   'FigureTitle'  - figure window title (default: 'Allometric Tree QSM')
%   'FastMode'     - logical; single NaN-separated plot3 for quick preview
%                   (ignores per-cylinder line widths, default: false)
%
% Note on singletree_vis.m comparison:
%   Original:  plot3(..., 'g', 'LineWidth', 3)   ← constant for all
%   This file: per-cylinder, radius-proportional line width + optional taper
%
% Note on ModQSM compatibility:
%   Works with both qsm and modqsm structs.  modqsm cylinders have
%   start_radius = end_radius = radius (no taper within merged segments).
%   moisture is zeroed in modqsm; use ColorBy 'wood' or 'branchorder'.
%
% Note on view angle:
%   Default is view(3) — MATLAB isometric (azimuth -37.5°, elev 30°).
%   This reveals branch curvature that is hidden at low elevations.
%   Rotate freely in the figure window after rendering.
%
% Example:
%   tree = readAlloTree('data/tree_1.txt');
%   qsm  = alloTreeToQSM(tree);
%   plotAlloTree(qsm, 'ColorBy', 'wood', 'FigureTitle', 'Red Pine');
%
% See also: alloTreeToQSM, readAlloTree

% ---- parse options -------------------------------------------------------
p = inputParser;
addParameter(p, 'ColorBy',      'wood',                @ischar);
addParameter(p, 'MaxLineWidth', 8,                     @isnumeric);
addParameter(p, 'MinLineWidth', 0.3,                   @isnumeric);
addParameter(p, 'FigureTitle',  'Allometric Tree QSM', @ischar);
addParameter(p, 'FastMode',     false,                 @islogical);
parse(p, varargin{:});
opt = p.Results;

cyl      = qsm.cylinder;
startPts = cyl.start;            % Nx3
dirVecs  = cyl.axis;             % Nx3  unit vectors
lengths  = cyl.length(:);        % Nx1  (force column — modqsm may return row)
r_start  = cyl.start_radius(:); % Nx1  start radius (force column)
r_end    = cyl.end_radius(:);   % Nx1  end radius   (force column)
r_mean   = cyl.radius(:);       % Nx1  mean radius  (force column)
N        = size(startPts, 1);

% ---- compute mid and end points ------------------------------------------
midPts = startPts + (dirVecs .* (lengths * 0.5));   % Nx3
endPts = startPts + (dirVecs .* lengths);            % Nx3

% ---- line widths (radius-proportional, min-max normalised) ---------------
% Use global min/max across both start and end radii for a consistent scale
all_r = [r_start; r_end];
r_min = min(all_r);
r_max = max(all_r);
r_rng = max(r_max - r_min, eps);
lw_range = opt.MaxLineWidth - opt.MinLineWidth;

lw_s = opt.MinLineWidth + (r_start - r_min) / r_rng * lw_range;   % Nx1 start lw
lw_e = opt.MinLineWidth + (r_end   - r_min) / r_rng * lw_range;   % Nx1 end lw

% ---- wood / bark colour palette ------------------------------------------
% Bark colours from dark (thick trunk) to light tan (thin twig).
% Three anchor colours define the palette:
wood_dark = [0.22 0.11 0.04];   % near-black bark
wood_mid  = [0.55 0.27 0.07];   % saddle brown
wood_tan  = [0.82 0.67 0.45];   % warm tan twig
wood_cmap = [interp1([0 0.5 1], [wood_dark(1) wood_mid(1) wood_tan(1)], linspace(0,1,256)'), ...
             interp1([0 0.5 1], [wood_dark(2) wood_mid(2) wood_tan(2)], linspace(0,1,256)'), ...
             interp1([0 0.5 1], [wood_dark(3) wood_mid(3) wood_tan(3)], linspace(0,1,256)')];

% ---- compute colours per cylinder ----------------------------------------
switch lower(opt.ColorBy)
    case 'wood'
        % Dark bark on low branch orders → light tan on high orders
        bo    = max(double(cyl.BranchOrder(:)), 0);   % force column
        bo_mx = max(bo);
        if bo_mx == 0; bo_mx = 1; end
        norm_bo = bo / bo_mx;
        colors  = interp1(linspace(0,1,256), wood_cmap, norm_bo, 'linear', 'extrap');

    case 'branchorder'
        bo    = max(double(cyl.BranchOrder(:)), 0);   % force column
        bo_mx = max(bo);
        if bo_mx == 0; bo_mx = 1; end
        cmap   = parula(256);
        colors = interp1(linspace(0,1,256), cmap, bo/bo_mx, 'linear', 'extrap');

    case 'radius'
        r_norm = (r_mean - r_min) / r_rng;
        cmap   = copper(256);
        colors = interp1(linspace(0,1,256), cmap, r_norm, 'linear', 'extrap');

    case 'moisture'
        m      = cyl.moisture(:);                      % force column
        m_norm = (m - min(m)) / max(max(m) - min(m), eps);
        cmap   = cool(256);
        colors = interp1(linspace(0,1,256), cmap, m_norm, 'linear', 'extrap');

    otherwise  % 'uniform'
        colors = repmat([0.18 0.55 0.18], N, 1);   % forest green
end

% ---- create figure -------------------------------------------------------
figure('Color', 'w', 'Name', opt.FigureTitle);
hold on;
axis equal; grid off; axis on;
xlabel('X (m)'); ylabel('Y (m)'); zlabel('Z (m)');
title(opt.FigureTitle, 'Interpreter', 'none');

if opt.FastMode
    % ---- fast path: single NaN-separated plot3 (mean radius, mean colour) -
    xd = reshape([startPts(:,1)'; endPts(:,1)'; nan(1,N)], [], 1);
    yd = reshape([startPts(:,2)'; endPts(:,2)'; nan(1,N)], [], 1);
    zd = reshape([startPts(:,3)'; endPts(:,3)'; nan(1,N)], [], 1);
    lw_mean = (opt.MinLineWidth + opt.MaxLineWidth) / 2;
    plot3(xd, yd, zd, '-', 'Color', mean(colors,1), 'LineWidth', lw_mean);

else
    % ---- detailed path: tapered cylinders --------------------------------
    % Each cylinder is split into two segments:
    %   start → mid  with line width proportional to start_radius
    %   mid   → end  with line width proportional to end_radius
    % This approximates the tapered frustum seen in STL renderings.

    for i = 1:N
        clr = colors(i,:);

        % First half: start → midpoint (thicker, driven by start_radius)
        plot3([startPts(i,1), midPts(i,1)], ...
              [startPts(i,2), midPts(i,2)], ...
              [startPts(i,3), midPts(i,3)], ...
              '-', 'Color', clr, 'LineWidth', lw_s(i));

        % Second half: midpoint → end (thinner, driven by end_radius)
        plot3([midPts(i,1), endPts(i,1)], ...
              [midPts(i,2), endPts(i,2)], ...
              [midPts(i,3), endPts(i,3)], ...
              '-', 'Color', clr, 'LineWidth', lw_e(i));
    end
end

view(3);   % isometric (azimuth -37.5°, elevation 30°) — reveals branch curvature
hold off;

fprintf('plotAlloTree: rendered %d cylinders  (FastMode=%d, ColorBy=''%s'')\n', ...
    N, opt.FastMode, opt.ColorBy);
end
