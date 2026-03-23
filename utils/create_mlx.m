% CREATE_MLX  Convert main_demo.m to a MATLAB Live Script (main_demo.mlx).
%
% Run this script ONCE from the project root in MATLAB R2019a or later.
% It uses MATLAB's internal Live Editor API to produce a properly formatted
% .mlx file with executable code sections.
%
% Usage (from project root):
%   run('utils/create_mlx.m')
%
% If the .mlx included in the repo does not open correctly (MATLAB version
% differences can affect the XML format), this script regenerates it from
% the plain .m file.

src_m   = fullfile(pwd, 'main_demo.m');
dst_mlx = fullfile(pwd, 'main_demo.mlx');

if ~isfile(src_m)
    error('create_mlx: main_demo.m not found at: %s', src_m);
end

fprintf('Converting %s -> %s ...\n', src_m, dst_mlx);

try
    % MATLAB R2019a+ internal converter
    matlab.internal.liveeditor.openAndConvert(src_m, dst_mlx);
    fprintf('Done.  Saved to: %s\n', dst_mlx);
catch ME
    warning('create_mlx:failed', ...
        ['matlab.internal.liveeditor.openAndConvert failed:\n  %s\n\n' ...
         'Alternative: open main_demo.m in the Live Editor, then\n' ...
         'File -> Save As -> MATLAB Live Code File (*.mlx).'], ME.message);
end
