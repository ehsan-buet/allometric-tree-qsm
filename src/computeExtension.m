function extension = computeExtension(parent_idx, axis)
% COMPUTEEXTENSION  Find the 'extension' cylinder for each node in a QSM.
%
% In TreeQSM convention each cylinder has an 'extension': the one child
% cylinder that CONTINUES the same branch with the smallest direction
% change.  Branching children (larger angle change) are NOT the extension.
%
% Rules:
%   - No children           → extension = 0
%   - Exactly one child     → that child is the extension
%   - Multiple children     → child with maximum axis dot product
%                             (smallest angular deviation) is the extension
%
% Syntax:
%   extension = computeExtension(parent_idx, axis)
%
% Inputs:
%   parent_idx  Nx1  1-based parent index into cylinder arrays (0 = root)
%   axis        Nx3  unit direction vectors for each cylinder
%
% Output:
%   extension   Nx1  1-based extension index (0 = no continuation)
%
% Example:
%   ext = computeExtension(qsm.cylinder.parent, qsm.cylinder.axis);
%
% See also: simplifyQSM, alloTreeToQSM

N = numel(parent_idx);

% ---- build children list ------------------------------------------------
children = cell(N, 1);   % children{i} = row vector of child indices
for i = 1:N
    p = parent_idx(i);
    if p >= 1 && p <= N
        children{p}(end+1) = i;
    end
end

% ---- determine extension for each cylinder ------------------------------
extension = zeros(N, 1, 'int32');

for i = 1:N
    kids = children{i};
    if isempty(kids)
        extension(i) = 0;                      % leaf — no continuation

    elseif numel(kids) == 1
        extension(i) = kids(1);                % only one child → must be extension

    else
        % Multiple children: pick the one most aligned with current axis
        dots = zeros(1, numel(kids));
        ai   = axis(i, :);                     % 1x3
        for k = 1:numel(kids)
            dots(k) = dot(ai, axis(kids(k), :));
        end
        [~, best]  = max(dots);
        extension(i) = kids(best);
    end
end
end
