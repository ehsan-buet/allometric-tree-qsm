function order = computeBranchOrder(parent_idx)
% COMPUTEBRANCHORDER  Compute graph depth (branch order) for every cylinder.
%
% Performs a breadth-first search (BFS) from all root cylinders (those with
% parent_idx == 0) and assigns each cylinder the number of parent-steps to
% the nearest root.
%
%   Root cylinders         -> order 0
%   Direct children        -> order 1
%   Children of children   -> order 2
%   ... and so on
%
% This provides a simple topological measure of branch hierarchy.  For a
% standard single-stem tree there is exactly one root (the trunk base).
%
% Syntax:
%   order = computeBranchOrder(parent_idx)
%
% Input:
%   parent_idx - Nx1 integer vector; parent_idx(i) is the 1-based index of
%                the parent cylinder.  Value 0 indicates a root (no parent).
%
% Output:
%   order - Nx1 double; non-negative integers.  Cylinders that are
%           disconnected from every root receive order = -1 with a warning.
%
% See also: alloTreeToQSM

N = numel(parent_idx);
order = -ones(N, 1);

% ---- find roots ---------------------------------------------------------
roots = find(parent_idx == 0);
if isempty(roots)
    warning('computeBranchOrder:noRoot', ...
        'No root cylinder found (no cylinder with parent_idx == 0). All orders set to 0.');
    order(:) = 0;
    return;
end
order(roots) = 0;

% ---- BFS ----------------------------------------------------------------
% Pre-build a children lookup for O(N) per-node access.
% children{i} = list of cylinder indices whose parent is i.
children = cell(N, 1);
for i = 1:N
    p = parent_idx(i);
    if p > 0 && p <= N
        children{p}(end+1) = i;   %#ok<AGROW>
    end
end

queue = roots(:);                          % initialise queue with roots
while ~isempty(queue)
    curr      = queue(1);
    queue(1)  = [];                        % dequeue (pop front)
    for k = 1:numel(children{curr})
        child = children{curr}(k);
        if order(child) < 0              % not yet visited
            order(child) = order(curr) + 1;
            queue(end+1) = child;          %#ok<AGROW>  enqueue
        end
    end
end

% ---- report disconnected nodes ------------------------------------------
unreachable = sum(order < 0);
if unreachable > 0
    warning('computeBranchOrder:unreachable', ...
        '%d cylinder(s) are unreachable from all roots; their order is -1.', ...
        unreachable);
end
end
