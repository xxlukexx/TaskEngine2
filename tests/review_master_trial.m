function [row,summary,q,intervals,cycles] = review_master_trial(run,row,hz,log)
% Review one staged trial or its partial record after an exception. Pauses
% are legitimate. A long interval does not establish a missed exposure.
    cycles = table;
    timingFile = fullfile(run,'timing.mat');
    [summary,f,events,q] = teReviewTiming(timingFile);
    assert(abs(q.intervalSecs - 1/hz)<1e-9,'Incorrect reference rate.')
    row.Quality = string(q.status);
    row.Targets = q.targets;
    row.Calls = nnz(f.Animating);
    row.TotalCalls = height(f);
    row.ClockGaps = q.clockGaps;
    row.ClockMedianMs = 1000*q.medianIntervalSecs;
    row.LinkedEvents = q.linkedEvents;
    row.TimedEvents = height(events);
    row.MissedEstimate = q.estimatedMissed;
    row.PreviewCalls = nnz(isfinite(f.PreviewSubmitSecs));
    row.PatchCalls = nnz(f.LightPatchWhite);
    dt = 1000 * diff(f.VBLSecs);
    pair = f.Animating(1:end-1) & f.Animating(2:end) & ...
        ~f.FirstInBlock(2:end) & diff(f.Owner)==0 & ...
        f.VBLSecs(1:end-1)>0 & f.VBLSecs(2:end)>0 & isfinite(dt);
    intervals = dt(pair);
    row.Pairs = numel(intervals);
    if ~isempty(intervals)
        row.Long = nnz(intervals>1500/hz);
        row.Short = nnz(intervals<500/hz);
        row.MedianMs = median(intervals);
        row.P99Ms = prctile(intervals,99);
        row.MaxMs = max(intervals);
    end
    if row.Status=="failed", return, end

    % During a battery the tracker is still being written. Use the live
    % slice then, and the same saved row boundaries when reopening it.
    operator = load(fullfile(run,'operator.mat'));
    if nargin<4 || ~isfield(operator,'logRange')
        trackerRoot = run;
        if isfield(operator,'logRange')
            trackerRoot = fileparts(fileparts(run));
        end
        file = dir(fullfile(trackerRoot,'**','tracker_*.mat'));
        assert(isscalar(file),'Expected exactly one tracker file.')
        saved = load(fullfile(file.folder,file.name),'tracker');
        log = saved.tracker.Log;
        if isfield(operator,'logRange')
            first = operator.logRange(1);
            last = operator.logRange(2);
            log = log(first:last);
        end
    end
    topics = cellfun(@(entry) string(entry.topic),log);
    assert(~any(topics=="trial_error"))
    row.Rows = nnz(topics=="trial_log_data");
    row.Events = nnz(topics=="event");
    row.MovieFrames = nnz(topics=="movie_frame_time");
    row.TabPolls = operator.tabPolls;
    if row.Task=="vis_ss" && row.Rows==1
        [icon,cycles] = review_vis_ss(timingFile,15);
        row.IconHz = icon.CycleHz;
        row.FirstCycleMs = cycles.PeriodMs(1);
        row.CyclesOutside = icon.Outside;
        if height(cycles)>1
            row.AfterFirstHz = 1000/mean(cycles.PeriodMs(2:end));
        end
    end
    row.Status = "recorded";
    if isfield(operator,'logRange') && row.Rows>0
        % The relay buffers events until flush. A failed preceding list
        % must never contribute markers to this block's reported counts.
        trials = log(topics=="trial_log_data");
        markers = log(topics=="event");
        trialIDs = cellfun(@(t) string(t.trialguid),trials);
        belongs = cellfun(@(marker) any(string(marker.trialguid)==trialIDs),markers);
        if ~all(belongs)
            row.Status = "review";
            row.Note = "Tracker range contains events from another trial.";
        end
    end
    if row.Task=="singing"
        % A static operator screen. Check the actual three recorded codes.
        codes = string(events.Event);
        if ~isequal(codes(ismember(codes,["180","181","182"])), ["180";"181";"182"])
            row.Status = "review";
            row.Note = "Expected the three singing markers in order.";
        end
    end
    if row.Rows==0 || (row.Calls<3 && row.Task~="singing") || q.invalid>0 || q.overflow
        row.Status = "review";
        row.Note = "Check trial rows, sparse animation or invalid timing.";
    end
    % With a warm presenter even the one-millisecond debug phases can
    % produce several flips. Compare image markers with the requested
    % picture time instead of relying on a low call count alone.
    if row.Task=="fleetingfilms" && row.Rows==1
        trial = log{topics=="trial_log_data"};
        onsets = [trial.imageonset1 trial.imageonset2 trial.imageonset3];
        offsets = [trial.imageoffset1 trial.imageoffset2 trial.imageoffset3];
        if all(offsets-onsets < trial.pictime - 1/hz)
            row.Status = "review";
            row.Note = "All three image phases were short. Check hard_debug.";
        end
    end
    if row.Task=="vissearch_ox" && row.Rows==1
        trial = log{topics=="trial_log_data"};
        if isfield(trial,'first_look_aoi_idx') && isfield(trial,'no_looks_to_any_item')
            hasLook = any(isfinite(trial.first_look_aoi_idx));
            if hasLook == trial.no_looks_to_any_item
                row.Status = "review";
                row.Note = "First look and no_looks_to_any_item disagree.";
            end
        end
    end
    if row.Task=="ph2_mmn"
        tones = log(topics=="trial_log_data");
        complete = cellfun(@(tone) isfield(tone,'onset_snd') && ...
            isscalar(tone.onset_snd) && isfinite(tone.onset_snd) && ...
            isscalar(tone.offset_snd) && tone.offset_snd>tone.onset_snd && ...
            isscalar(tone.stimulus_code), tones);
        if numel(tones)~=3 || ~all(complete)
            row.Status = "review";
            row.Note = "Expected three complete MMN tone records.";
        end
    end
    if row.Task=="reading"
        onset = find(cellfun(@(x) isequal(x,'READING_EN_ONSET'), events.Event));
        offset = find(cellfun(@(x) isequal(x,'READING_EN_OFFSET'), events.Event));
        if ~isscalar(onset) || ~isscalar(offset) || onset >= offset
            row.Status = "review";
            row.Note = "Expected READING_EN_ONSET followed by READING_EN_OFFSET.";
        end
    end
end
