function [trials, cycles] = review_vis_ss(file, intendedHz)
% Count image-on cycles in vis_ss using PTB VBL estimates. The shared
% vis_ss task draws exactly one buffered icon during the on half-cycle
% and none during the off half. Neither a pulse nor a marker proves exposure.
% Use this only for the non-fixation icon trials in manual_timing_tasks.

    if nargin == 2
        validateattributes(intendedHz,{'double'},{'scalar','finite','positive','real'})
    end
    [~,frames,~,quality] = teReviewTiming(file);
    rows = frames.Task == "vis_ss" & frames.Animating == 1;
    assert(any(rows),'No vis_ss animations found.')
    ids = unique(frames.TrialGUID(rows),'stable');
    trials = table(ids,'VariableNames',{'TrialGUID'});
    cycles = cell(height(trials),1);
    for k = 1:height(trials)
        f = frames(rows & frames.TrialGUID == ids(k),:);
        assert(all(ismember(f.BufferedStimuli,[0 1])) && ...
            f.BufferedStimuli(1) == 0 && f.BufferedStimuli(end) == 0, ...
            'Expected the initial and final clears around one icon.')
        assert(all(isfinite(f.VBLSecs)) && all(diff(f.VBLSecs)>0), ...
            'Cannot estimate frequency with missing or unordered VBL times.')

        % Use complete onset-to-onset periods. Keep the last partial cycle
        % in the frame recording but exclude it from the frequency estimate.
        onset = find(diff(f.BufferedStimuli) == 1) + 1;
        offset = find(diff(f.BufferedStimuli) == -1) + 1;
        assert(numel(onset) >= 2 && numel(onset) == numel(offset))
        first = onset(1:end-1);
        last = onset(2:end);
        c = f(first,{'TrialGUID','Presentation','VBLSecs','TargetIndex'});
        c.OnCalls = offset(1:end-1) - first;
        c.OffCalls = last - offset(1:end-1);
        c.PeriodMs = 1000 * diff(f.VBLSecs(onset));
        if nargin == 2
            % Count both fast and slow cycles. A half-refresh tolerance is
            % a diagnostic convention, not a validated study criterion.
            c.ErrorMs = c.PeriodMs - 1000/intendedHz;
            c.Outside = abs(c.ErrorMs) > 500*quality.intervalSecs;
            trials.Outside(k) = nnz(c.Outside);
        end
        cycles{k} = c;
        trials.Cycles(k) = height(c);
        trials.CallHz(k) = 1000 * sum(diff(onset)) / sum(c.PeriodMs);
        trials.CycleHz(k) = 1000 / mean(c.PeriodMs);
        trials.LongestMs(k) = max(c.PeriodMs);
        trials.Scheduled(k) = nnz(f.Scheduled);
        trials.Late(k) = nnz(f.LateIntervals > 0);
    end
    cycles = vertcat(cycles{:});
end
