function [predicted, diagnostics] = teEstimateRefresh(grid, stimulus, interval, allowance)
% Find candidate Core Video refreshes. A timestamp marks a prediction, not
% proof of presentation. Without a calibrated allowance only review cadence.

    validateattributes(interval, {'double'}, {'real','scalar','finite','positive'})
    predicted = nan(size(stimulus));
    diagnostics.samples = numel(grid);
    diagnostics.gaps = nan;
    diagnostics.short = nan;
    diagnostics.medianSecs = nan;
    diagnostics.ordered = false;
    if numel(grid) < 2, return, end

    delta = diff(grid);
    diagnostics.ordered = all(isfinite(grid)) && all(delta > 0);
    diagnostics.gaps = nnz(delta > 1.5 * interval);
    diagnostics.short = nnz(delta < .5 * interval);
    diagnostics.medianSecs = median(delta);
    if ~diagnostics.ordered || isempty(allowance), return, end
    validateattributes(allowance, {'double'}, ...
        {'real','scalar','finite','nonnegative','<',interval / 2})

    % Reject extrapolation, queries across gaps, and intervals inconsistent
    % with the requested mode. Do not snap to the far side of a lost callback.
    query = stimulus - allowance;
    index = interp1(grid, (1:numel(grid))', query, 'next', nan);
    candidate = find(isfinite(index) & index > 1);
    local = delta(index(candidate)-1);
    keep = abs(local - interval) <= .05 * interval;
    rows = candidate(keep);
    predicted(rows) = grid(index(rows));
end
