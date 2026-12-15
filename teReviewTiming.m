function [summary, frames, events, quality] = teReviewTiming(file, allowanceSecs)
% Review a saved timing MAT file. Match events only by exact TE flip time
% within a trial. A dispatch or gaze sample does not imply a visible change.
% Optional Core Video alignment requires an explicit setup-specific allowance.

    if nargin < 2, allowanceSecs = []; end
    data = load(file, 'frames', 'setup', 'events', 'refresh');
    frames = data.frames;
    events = data.events;
    interval = 1 / data.setup.refreshHz;
    n = height(frames);
    frames.Presentation = (1:n)';
    frames.Scheduled = isfinite(frames.TargetSecs);
    frames.ErrorMs = 1000 * (frames.VBLSecs - frames.TargetSecs);
    frames.LateIntervals = max(0, round(frames.ErrorMs / (1000 * interval)));
    frames.LateIntervals(~frames.Scheduled) = nan;
    frames.Early = frames.ErrorMs < -500 * interval;
    frames.ReturnMs = 1000 * (frames.FinishedSecs - frames.EntrySecs);
    frames.SubmitMarginMs = 1000 * (frames.TargetSecs - frames.SubmittedSecs);
    frames.PreviewCallMs = 1000 * (frames.PreviewSubmittedSecs - frames.PreviewSubmitSecs);
    frames.SampleToFlipMs = 1000 * (frames.FlipTE - frames.ReplaySampleTE);

    frames.CompositeMs = 1000 * (frames.SubmitSecs - frames.CompositeStartSecs);
    frames.PreviewWaitMs = 1000 * (frames.PreviewReturnedSecs - frames.PreviewWaitSecs);
    frames.MainWaitMs = 1000 * (frames.MainReturnedSecs - frames.MainWaitSecs);

    % Keep measured dispatch durations separate
    % from the frame to which the supplied timestamp actually refers.
    events.Presentation = nan(height(events),1);
    events.RelayMs = 1000 * (events.ReturnSecs - events.DispatchSecs);
    if n > 0 && ~isempty(events)
        returned = frames.FlipTE;
        if ismember('ReturnedTE',frames.Properties.VariableNames)
            returned = frames.ReturnedTE;
        end
        [time, first] = unique(returned, 'first');
        [~, last] = unique(returned, 'last');
        [matched, index] = ismember(events.EventTE, time);
        candidate = find(matched);
        row = first(index(candidate));
        exact = row == last(index(candidate)) & ...
            events.TrialGUID(candidate) == frames.TrialGUID(row);
        events.Presentation(candidate(exact)) = row(exact);
    end

    % Core Video describes the display clock. Never fill a missing callback
    % with a synthetic timestamp or overwrite a raw PTB estimate.
    [frames.PredictedSecs, cadence] = teEstimateRefresh( ...
        data.refresh.OutputSecs, frames.StimSecs, interval, allowanceSecs);
    quality.clock = data.setup.clockStatus;
    quality.overflow = data.setup.overflow;
    quality.syncSkipped = data.setup.skipSyncTests ~= 0;
    quality.intervalSecs = interval;
    quality.status = 'unverified';
    quality.clockGaps = cadence.gaps;
    quality.clockShort = cadence.short;
    quality.medianIntervalSecs = cadence.medianSecs;
    quality.clockOrdered = cadence.ordered;
    quality.rateMismatch = abs(cadence.medianSecs - interval) > .05 * interval;
    quality.allowanceSecs = allowanceSecs;
    quality.calls = n;
    quality.targets = nnz(frames.Scheduled);
    quality.submittedAfterTarget = nnz(frames.SubmitMarginMs < 0);
    quality.estimatedMissed = sum(frames.LateIntervals,'omitnan');
    if ~quality.targets, quality.estimatedMissed = nan; end
    quality.budgetSkipped = nnz(frames.BudgetSkipped);
    quality.linkedEvents = nnz(isfinite(events.Presentation));
    quality.clockSamples = cadence.samples;
    quality.candidates = nnz(isfinite(frames.PredictedSecs));
    quality.invalid = nnz(~isfinite(frames.VBLSecs) | frames.VBLSecs <= 0);
    quality.violations = nnz(frames.LateIntervals > 0 | frames.Early);
    if quality.syncSkipped || quality.invalid || isempty(frames)
        quality.status = 'unqualified';
    elseif quality.violations || quality.overflow || quality.clockGaps > 0 || ...
            quality.clockShort > 0 || quality.rateMismatch || ~quality.clockOrdered
        quality.status = 'review';
    end

    % Group by contiguous task and trial ownership. Owner is an ordinal
    % within this recording. It also covers isolated prompts and block work.
    summary = table;
    if n == 0, return, end
    group = frames.Owner;
    first = [true; diff(group) ~= 0];
    summary = frames(first, {'Owner','Task','TrialGUID'});
    summary.Calls = accumarray(group,1);
    summary.Scheduled = accumarray(group, double(frames.Scheduled));
    summary.Late = accumarray(group, double(frames.LateIntervals > 0));
    summary.Early = accumarray(group, double(frames.Early));
    summary.EstimatedMissed = accumarray(group, frames.LateIntervals, [], ...
        @(x) sum(x,'omitnan'));
    summary.SubmittedLate = accumarray(group, double(frames.SubmitMarginMs < 0));
    summary.EstimatedMissed(summary.Scheduled == 0) = nan;
    summary.SkippedPreview = accumarray(group, frames.BudgetSkipped);
    summary.PreviewRequests = accumarray(group, double(isfinite(frames.PreviewSubmitSecs)));
    summary.PatchCalls = accumarray(group, frames.LightPatchWhite);
    summary.MedianCallMs = accumarray(group, frames.ReturnMs, [], @median);
    summary.MaxCallMs = accumarray(group, frames.ReturnMs, [], @max);
end
