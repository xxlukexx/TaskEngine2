function [longest, slow] = teHalfRateRun(intervals, valid, expected)
% Distinguish consistent two-refresh pacing from more general slow runs.
    periods = intervals(:)/expected;
    assert(numel(periods)==numel(valid))
    longest = runLength(valid(:) & abs(periods-2)<=.25);
    slow = runLength(valid(:) & isfinite(periods) & periods>1.5);
end

function longest = runLength(selected)
% A break in the animation interrupts a run even on the same trial.
    change = diff([false;selected;false]);
    longest = max([0;find(change==-1)-find(change==1)]);
end
