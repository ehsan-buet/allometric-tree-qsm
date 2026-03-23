function vals = parsePermittivity(line)
% PARSEPERMITTIVITY  Extract four dielectric permittivity values from a line.
%
% The tree .txt file stores permittivity as four whitespace-separated numbers
% on one line after the '=' sign:
%   Permittivity = 	 1.829e+00	-1.780e-01	 1.837e+00	-9.703e-02
%
% The four values represent:
%   [eps_r_hh_re, eps_r_hh_im, eps_r_vv_re, eps_r_vv_im]
% (real and imaginary parts of the effective dielectric permittivity for
%  horizontal and vertical polarisations, as used in EM scattering models).
%
% Syntax:
%   vals = parsePermittivity(line)
%
% Input:
%   line - character row vector (the Permittivity line from the file)
%
% Output:
%   vals - 1x4 double; NaN-padded if fewer than 4 numbers are found
%
% See also: parseLineValue, readAlloTree

vals = NaN(1, 4);

if ~ischar(line) || isempty(line)
    return;
end

idx = strfind(line, '=');
if isempty(idx)
    return;
end

val_str = strtrim(line(idx(1) + 1 : end));

% Split on any whitespace and collect non-empty tokens
tokens = regexp(val_str, '[^\s]+', 'match');
nums   = cellfun(@str2double, tokens);
nums   = nums(~isnan(nums));          % keep only successfully parsed numbers

n = min(4, numel(nums));
if n > 0
    vals(1:n) = nums(1:n);
end
end
