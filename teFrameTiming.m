function t = teFrameTiming(t, refreshHz)
% Describe consecutive, immediately requested flips during an animation.
% Use the configured display rate as the reference. Estimating the target
% from the observed intervals would hide a sustained half-rate animation.
% All derived times are milliseconds. Durations around Screen calls include
% any blocking in the graphics driver. They do not measure GPU time alone.

    validateattributes(refreshHz, {'numeric'}, {'scalar','finite','positive'})
    target = 1000 / refreshHz;

% Work submitted for this frame

    t.DrawMs = 1000 * (t.CompositeStartSecs - t.DrawStartSecs);
    t.MainCompositeMs = 1000 * (t.SubmitSecs - t.CompositeStartSecs);
    t.MainWaitMs = 1000 * (t.MainReturnedSecs - t.MainWaitSecs);
    t.MainSubmitMs = 1000 * (t.SubmittedSecs - t.SubmitSecs);
    t.PreviewUpdateMs = 1000 * (t.PreviewCompositeSecs - t.PreviewStartSecs);
    t.PreviewCompositeMs = 1000 * (t.PreviewSubmitSecs - t.PreviewCompositeSecs);
    t.PreviewSubmitMs = 1000 * (t.PreviewSubmittedSecs - t.PreviewSubmitSecs);
    t.PreviewWaitMs = 1000 * (t.PreviewReturnedSecs - t.PreviewWaitSecs);

% A preview can overlap the main flip. Only the time remaining after the
% last stimulus onset consumes the next frame's budget. Do not sum the two
% windows' flip times or charge this frame's preview to its own submission.

    previous = find(~logical(t.FirstInBlock)) - 1;
    current = previous + 1;
    t.PreviousTailMs = nan(height(t), 1);
    t.PreviousPreviewWaitMs = nan(height(t), 1);
    t.BetweenCallsMs = nan(height(t), 1);
    t.SubmitAfterStimMs = nan(height(t), 1);
    t.PreviousTailMs(current) = 1000 * ...
        (t.FinishedSecs(previous) - t.StimSecs(previous));
    t.PreviousPreviewWaitMs(current) = t.PreviewWaitMs(previous);
    t.BetweenCallsMs(current) = 1000 * ...
        (t.EntrySecs(current) - t.FinishedSecs(previous));
    t.SubmitAfterStimMs(current) = 1000 * ...
        (t.SubmitSecs(current) - t.StimSecs(previous));

% Count long intervals separately from PTB's signed deadline estimate.
% With unsynchronised timestamps these are estimates, not physical counts.

    t.TargetMs = repmat(target, height(t), 1);
    t.RefreshIntervals = t.FrameTime / target;
    t.EstimatedSkipped = round(t.RefreshIntervals) - 1;
    t.EstimatedSkipped(t.EstimatedSkipped < 0) = 0;
    invalid = ~isfinite(t.FrameTime) | t.FrameTime <= 0 | logical(t.FirstInBlock);
    t.EstimatedSkipped(invalid) = nan;

end
