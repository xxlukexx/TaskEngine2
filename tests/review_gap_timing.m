function [result,response] = review_gap_timing(folder)
% Follow the GEN2020 GAP task from its command markers to the next draws.
% In this version GAP_PS_ONSET and GAP_PS_GAZE precede DrawStim. These
% links depend on that task code and must not be generalised to other tasks.
% Keep the published SRT and simulated gaze times on their original clocks.

    file = dir(fullfile(folder,'**','tracker_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder,file.name),'tracker');
    log = saved.tracker.Log;
    rows = log(cellfun(@(x) strcmp(x.topic,'trial_log_data'),log));
    gap = find(cellfun(@(x) strcmp(x.target,'gap_trial'),rows));
    assert(~isempty(gap))
    file = dir(fullfile(folder,'**','eyetracking_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder,file.name),'eyetracker');
    data = saved.eyetracker;
    if isa(data,'uint8'), data = getArrayFromByteStream(data); end
    assert(strcmp(data.TrackerType,'replay') && isfield(data.Notepad,'FollowAOIs'))
    gaze = data.Buffer;
    assert(all(diff(gaze(:,1)) > 0))

    % Earlier reference runs have one animation block per trial. Require
    % the same number and check command boundaries before using that order.
    recording = fullfile(folder,'timing.mat');
    hasTiming = isfile(recording);
    if hasTiming
        saved = load(recording,'frames','events');
        frames = saved.frames;
        events = saved.events;
    else
        saved = load(fullfile(folder,'frames.mat'),'frames');
        frames = saved.frames;
        block = cumsum(frames.FirstInBlock);
        assert(max(block) == numel(rows))
        frames.FlipTE = (frames.Onset + frames.FlipOnset) / 1000;
    end

    % A second output reconstructs the lab GAP decision. The first output
    % also supports old recordings without sample delivery or playback times.
    if nargout > 1
        assert(hasTiming && data.SampleRate == 120)
        playbackFile = fullfile(folder,'playback.mat');
        hasPlayback = isfile(playbackFile);
        if hasPlayback
            commands = load(playbackFile,'playback');
            playback = commands.playback;
        end
        assert(isfield(data.Notepad.FollowAOIs,'Latency'))
        condition = strings(numel(gap),1);
        framesAfterUpdate = nan(numel(gap),1);
        stages = nan(numel(gap),14);
        sampleSRT = nan(numel(gap),1);
    end

    ids = strings(numel(gap),1);
    times = nan(numel(gap),7);
    valid = false(numel(gap),1);
    for k = 1:numel(gap)
        r = rows{gap(k)};
        ids(k) = string(r.trialguid);
        valid(k) = r.valid;
        times(k,1) = r.srt;
        if hasTiming
            f = frames(frames.TrialGUID == ids(k),:);
            markers = events(events.TrialGUID == ids(k),:);
            ps = find(strcmp(markers.Event,'GAP_PS_ONSET'));
            reward = find(strcmp(markers.Event,'GAP_PS_GAZE'));
            assert(isscalar(ps) && isscalar(reward))
            % The master task keeps command times in the event log alone.
            % The GEN2020 copy also saves both times in the trial row.
            psOnLoc = markers.EventTE(ps);
            rewOnLoc = markers.EventTE(reward);
            if isfield(r,'psonloc') || isfield(r,'rewonloc')
                assert(psOnLoc == r.psonloc && rewOnLoc == r.rewonloc)
            end
            first = find(f.EntrySecs >= markers.ReturnSecs(ps),1);
            next = find(f.EntrySecs >= markers.ReturnSecs(reward),1);
        else
            f = frames(block==gap(k),:);
            psOnLoc = r.psonloc;
            rewOnLoc = r.rewonloc;
            first = find(f.Onset >= psOnLoc*1000,1);
            next = find(f.Onset >= rewOnLoc*1000,1);
        end
        assert(r.srt == rewOnLoc - psOnLoc)
        assert(~isempty(first) && ~isempty(next) && first < next && ...
            f.BufferedStimuli(first)>0 && f.BufferedStimuli(next)>0)
        times(k,2) = f.FlipTE(first) - psOnLoc;
        times(k,3) = f.FlipTE(next) - rewOnLoc;

        % Use the same lateral shift as check_gen2020_et. This is a sample
        % in the trace, not necessarily the one that triggered the AOI hit.
        sample = find(gaze(:,1) >= psOnLoc & gaze(:,1) <= rewOnLoc & ...
            abs(gaze(:,2)-.5) > .15,1);
        if isempty(sample), continue, end
        shift = gaze(sample,1);
        times(k,4:6) = [shift - psOnLoc, rewOnLoc - shift, f.FlipTE(next) - shift];
        if hasTiming
            poll = find(f.DeliveredSampleTE >= shift,1);
            if ~isempty(poll)
                % Translate the end of the update via this frame's clock pair.
                times(k,7) = (f.FlipTE(poll)-shift) + (f.PollEndSecs(poll)-f.VBLSecs(poll));
            end
        end

        if nargout < 2
            continue
        end

        % The lab task requires 24 ms in the peripheral region. With
        % synthetic jumps to its centre at 120 Hz, the fourth continuous
        % sample is the earliest that can satisfy this requirement.
        condition(k) = string(r.condition);
        eligible = find(gaze(:,1) >= shift + .024,1);
        assert(eligible == sample + 3)
        side = sign(gaze(sample,2) - .5);
        inTarget = side * (gaze(sample:eligible,2) - .5) > .15;
        assert(all(inTarget) && all(gaze(sample:eligible,4) == 1))
        assert((side < 0) == strcmp(r.side,'1'))

        % For this replay only, the first lateral sample starts a sustained
        % target look. Verify both endpoints independently of the task code.
        if isfield(r,'srtsample')
            % The task stores the value available on return. The independent
            % display-to-shift measure below uses the confirmed drawable.
            returned = f.FlipTE(first);
            if ismember('ReturnedTE',f.Properties.VariableNames)
                returned = f.ReturnedTE(first);
            end
            assert(r.psfliptime == returned && r.psentrytime == shift)
            assert(r.srtsample == shift - returned)
            sampleSRT(k) = r.srtsample;
        end

        % RefreshDisplay submits the current image before polling gaze.
        % The simulated observer cannot affect an image already submitted.
        qualified = gaze(eligible,1);
        update = find(f.DeliveredSampleTE >= qualified,1);
        assert(~isempty(update) && update < next)
        assert(f.ReplaySampleTE(update+1) == f.DeliveredSampleTE(update))
        pollTime = f.FlipTE(update) + (f.PollEndSecs(update) - f.VBLSecs(update));
        returnTime = f.FlipTE(update) + (f.FinishedSecs(update) - f.VBLSecs(update));
        assert(pollTime >= qualified && rewOnLoc >= returnTime)

        % The reward branch issues its marker, starts a sound, draws and
        % calls RefreshDisplay. Only accept the playback within this window.
        entry = f.EntrySecs(next);
        presented = f.VBLSecs(next);
        soundSecs = NaN;
        if hasPlayback
            thisTrial = string(playback.TrialGUID) == ids(k);
            afterMarker = playback.StartSecs >= markers.ReturnSecs(reward);
            beforeDraw = playback.EndSecs <= entry;
            sound = playback(thisTrial & afterMarker & beforeDraw,:);
            assert(height(sound)==1,'Expected one reward playback command.')
            soundSecs = sound.EndSecs - sound.StartSecs;
        end
        markerToEntry = times(k,3) - (presented - entry);

        % Split the reward refresh into drawing, submission and the time
        % left until reported presentation. Gaze and preview work overlap
        % the last interval. A blocking submit can return after onset.
        submit = f.SubmitSecs(next);
        submitted = f.SubmittedSecs(next);
        stages(k,:) = [qualified - shift, pollTime - qualified, ...
            returnTime - pollTime, rewOnLoc - returnTime, ...
            soundSecs, markerToEntry - soundSecs, presented - entry, ...
            f.FlipTE(next) - qualified, shift - f.FlipTE(first), ...
            f.FlipTE(next) - f.FlipTE(first), f.FlipTE(next) - returnTime, ...
            submit - entry, submitted - submit, presented - submitted];
        framesAfterUpdate(k,1) = next - update;
    end
    result = [table(ids,valid,'VariableNames',{'TrialGUID','Valid'}), ...
        array2table(times*1000,'VariableNames',{'SRTMs','PeripheralCommandToFlipMs', ...
        'RewardCommandToFlipMs','ShiftMs','ShiftToRewardCommandMs', ...
        'ShiftToRewardFlipMs','ShiftToPollEndMs'})];
    if nargout > 1
        stageNames = {'DwellMs','EligibleToPollEndMs','PollEndToReturnMs', ...
            'ReturnToDecisionMs','PlayStimMs','OtherBeforeDrawMs','DrawToDisplayMs', ...
            'EligibleToDisplayMs','TargetDisplayToShiftMs','TargetDisplayToRewardMs', ...
            'ReturnToDisplayMs','EntryToSubmitMs','SubmitCallMs','SubmittedToDisplayMs'};
        response = [result, table(condition,framesAfterUpdate), ...
            array2table(1000*stages,'VariableNames',stageNames)];
        response.SampleSRTMs = 1000 * sampleSRT;
    end
end
