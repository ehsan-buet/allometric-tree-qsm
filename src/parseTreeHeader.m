function header = parseTreeHeader(fid)
% PARSETREEHEADER  Read and parse the 7-line header of an allometric tree file.
%
% Advances the file pointer past the header so the caller can immediately
% begin reading cylinder blocks.
%
% Header format (exactly 7 lines):
%   (empty line)
%   Tree properties :
%   height     <value>
%   radius     <value>
%   dbh        <value>
%   cdepth     <value>
%   cdepth     <value>
%
% Note: the header uses tab-separated "key\tvalue" pairs (no '=' sign),
% which is different from the cylinder block lines.  An 8th line (blank
% separator before the first cylinder block) is intentionally NOT consumed
% here — it is left for readAlloTree to handle as the standard per-block
% separator.
%
% Syntax:
%   header = parseTreeHeader(fid)
%
% Input:
%   fid - open file identifier (from fopen)
%
% Output:
%   header - struct with fields:
%     .height        - tree height [m]
%     .crown_radius  - crown radius [m]
%     .dbh           - diameter at breast height [m]
%     .cdepth1       - canopy depth 1 [m]
%     .cdepth2       - canopy depth 2 [m]
%
% See also: readAlloTree

header = struct('height',       NaN, ...
                'crown_radius', NaN, ...
                'dbh',          NaN, ...
                'cdepth1',      NaN, ...
                'cdepth2',      NaN);

fgetl(fid);                                          % line 1: blank
fgetl(fid);                                          % line 2: "Tree properties :"
header.height       = readLastToken(fgetl(fid));     % line 3: height
header.crown_radius = readLastToken(fgetl(fid));     % line 4: radius (crown)
header.dbh          = readLastToken(fgetl(fid));     % line 5: dbh
header.cdepth1      = readLastToken(fgetl(fid));     % line 6: cdepth
header.cdepth2      = readLastToken(fgetl(fid));     % line 7: cdepth
end

% -------------------------------------------------------------------------
function val = readLastToken(line)
% Extract the last whitespace-separated token and convert to double.
if ~ischar(line) || isempty(line)
    val = NaN;
    return;
end
tokens = regexp(strtrim(line), '\S+', 'match');
if isempty(tokens)
    val = NaN;
else
    val = str2double(tokens{end});
end
end
