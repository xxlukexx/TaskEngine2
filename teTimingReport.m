function [report, quality] = teTimingReport(file)
% Summarise contiguous animation intervals and image-on cycles per trial.
% A slow loop is a warning. Only a scheduled presentation has a deadline.
    [report, f, events, quality] = teReviewTiming(file);
    if isempty(report), return, end
    n = height(report);
    report.AnimationPairs = zeros(n,1);
    report.MedianHz = nan(n,1);
    report.LongIntervals = zeros(n,1);
    report.LongestHalfRateRun = zeros(n,1);
    report.SustainedHalfRate = false(n,1);
    report.LongestSlowRun = zeros(n,1);
    report.SustainedSlow = false(n,1);
    report.FlickerHz = nan(n,1);
    report.RequestedHz = nan(n,1);
    report.Onsets = zeros(n,1);
    report.PhaseP95Ms = nan(n,1);
    report.RateWarning = false(n,1);
    report.RecordingStatus = repmat(string(quality.status),n,1);
    boundaries = [find([true;diff(f.Owner)~=0]);height(f)+1];
    for k = 1:n
        rows = boundaries(k):boundaries(k+1)-1;
        t = f.VBLSecs(rows);
        dt = diff(t);
        anim = f.Animating(rows)==1;
        valid = anim(1:end-1) & anim(2:end) & ~f.FirstInBlock(rows(2:end)) & ...
            dt>0 & isfinite(dt) & t(1:end-1)>0;
        report.AnimationPairs(k) = nnz(valid);
        if any(valid)
            report.MedianHz(k) = 1/median(dt(valid));
            report.LongIntervals(k) = nnz(valid & dt>1.5*quality.intervalSecs);
            [report.LongestHalfRateRun(k),report.LongestSlowRun(k)] = ...
                teHalfRateRun(dt,valid,quality.intervalSecs);
            report.SustainedHalfRate(k) = report.LongestHalfRateRun(k)>=10;
            report.SustainedSlow(k) = report.LongestSlowRun(k)>=10;
        end
        if report.Task(k) ~= "vis_ss", continue, end

        % Use the icon onset to exclude fixation. A buffered icon followed
        % by a blank is one cycle irrespective of the light-patch width.
        linked = events.TrialGUID==report.TrialGUID(k) & isfinite(events.Presentation);
        names = string(events.Event(linked));
        index = events.Presentation(linked);
        marker = find(contains(names,"_ONSET_") & endsWith(names,"HZ"),1);
        if isempty(marker), continue, end
        target = str2double(extractBetween(names(marker),"_ONSET_","HZ"));
        if ~isscalar(target) || ~isfinite(target) || target<=0, continue, end
        report.RequestedHz(k) = target;
        first = index(marker);
        finish = find(names=="ICON_OFFSET" & index>first,1);
        if isempty(finish)
            report.RateWarning(k) = true;
            continue
        end
        block = first:index(finish);
        on = f.BufferedStimuli(block)>0;
        times = f.VBLSecs(block([true;diff(on)>0] & on));
        report.Onsets(k) = numel(times);
        if numel(times)<2 || any(~isfinite(times)) || any(diff(times)<=0)
            report.RateWarning(k) = true;
            continue
        end
        report.FlickerHz(k) = (numel(times)-1)/(times(end)-times(1));
        phase = times-times(1)-(0:numel(times)-1)'/target;
        report.PhaseP95Ms(k) = 1000*prctile(abs(phase),95);
        report.RateWarning(k) = abs(report.FlickerHz(k)/target-1)>.02;
    end
end
