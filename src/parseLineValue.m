function val = parseLineValue(line)
% PARSELINEVALUE  Extract the numeric value from a "key = value" formatted line.
%
% The tree .txt file uses lines of the form:
%   Length = 	 2.85646e+01
%   x	=	 4.80000e+01
%   Parent id = 	0
%
% This function finds the last '=' in the line and converts everything after
% it to a double.  Returns NaN if no '=' is found or if conversion fails.
%
% Syntax:
%   val = parseLineValue(line)
%
% Input:
%   line - character row vector (one line from the file)
%
% Output:
%   val  - scalar double; NaN on failure
%
% See also: parsePermittivity, parseTreeHeader, readAlloTree

if ~ischar(line) || isempty(line)
    val = NaN;
    return;
end

idx = strfind(line, '=');
if isempty(idx)
    val = NaN;
    return;
end

val_str = strtrim(line(idx(end) + 1 : end));
val     = str2double(val_str);
end
