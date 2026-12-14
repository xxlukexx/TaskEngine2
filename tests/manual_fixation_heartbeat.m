function manual_fixation_heartbeat(folder, definitions)
% Use the internal panel, simulated gaze and a recording-only EEG relay.
% Optionally supply the folder of GEN2020 EEG event definition functions.
    if nargin < 2, definitions = ''; end
    assert(~isfolder(folder) && isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    mkdir(folder)
    originalPath = path;
    restore = onCleanup(@() path(originalPath));
    if ~isempty(definitions), addpath(definitions), end
    checkSession(fullfile(folder, 'default'), false, definitions)
    checkSession(fullfile(folder, 'enabled'), true, definitions)
end

function checkSession(folder, enabled, definitions)
    mkdir(folder)
    pres = teGen2020Probe(teRegistry);
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.StampVideoOnSessionStart = false;
    pres.SilentMode = true;
    pres.SetMonitorDiagonal(24, 16, 9, 'inches')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_heartbeat';
    pres.Lists('fixture') = teList;
    pres.OpenWindow
    pres.Deadline = GetSecs + 40;
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.10, .45, 0)
    pres.EyeTracker = tracker;
    pres.EventRelays('log') = teEventRelay_Log(pres);
    eeg = teRecordingEEGRelay;
    assert(~pres.EEGHeartbeatEnabled)

    if enabled
        teConfigureGEN2020EEG(pres)
        assert(pres.EEGHeartbeatInterval == 8 && isequal(pres.EEGHeartbeatCodes, 224:239))
        expectError(@() pres.StartSession(), 'tePresenter:HeartbeatRelay')
        if ~isempty(definitions)
            restingvideos2_defineEvents(pres.Events)
            faceerp_defineEvents(pres.Events)
            aud_ss_defineEvents(pres.Events)
            audgate_defineEvents(pres.Events, 'pip')
            resting_pond_defineEvents(pres.Events)
            tactgate_defineEvents(pres.Events)
            fprintf('Loaded GEN2020 EEG dictionary, %d keys including defaults.\n', pres.Events.Count)
        end
        pres.EventRelays('eeg') = eeg;
        pres.EEGHeartbeatCodes = [224 224];
        expectError(@() pres.StartSession(), 'tePresenter:HeartbeatCodes')
        pres.EEGHeartbeatCodes = 247;
        expectError(@() pres.StartSession(), 'tePresenter:HeartbeatCodeCollision')
        teConfigureGEN2020EEG(pres)
    else
        pres.EventRelays('eeg') = eeg;
    end

    pres.StartSession()
    pres.CurrentVariables = hstruct(struct('type', 'trial'));
    if enabled
        expectError(@() pres.SendEvent(224), 'tePresenter:HeartbeatCodeCollision')
        pres.Events('LATE_OVERLAP') = struct('eeg', 225);
        expectError(@() pres.SendRegisteredEvent('LATE_OVERLAP'), ...
            'tePresenter:HeartbeatCodeCollision')
    end

    % Test all four termination reasons, including a skip without a flip.
    gaze = teFixation(pres, 'useeyetracker', true);
    assert(strcmp(gaze.reason, 'gaze') && ~gaze.skipped && isfinite(gaze.onset))
    assert(gaze.offset - gaze.onset >= .050)
    pres.SkipAllFixations = true;
    skipped = teFixation(pres);
    pres.SkipAllFixations = false;
    assert(strcmp(skipped.reason, 'skip_all') && isnan(skipped.onset))
    seconds = [.45; .55];
    role = ["default"; "default"];
    key = ["Tab"; "Tab"];
    down = [true; false];
    pres.StartKeyboardReplay(table(seconds, role, key, down));
    manual = teFixation(pres);
    pres.StopKeyboardReplay()
    assert(strcmp(manual.reason, 'manual') && manual.skipped)
    pres.ExitTrialNow = true;
    stopped = teFixation(pres);
    pres.ExitTrialNow = false;
    assert(strcmp(stopped.reason, 'exit') && stopped.skipped)
    expected = {gaze, skipped, manual, stopped};
    fprintf('Fixation exits checked. Gaze marker interval %.3f s.\n', gaze.offset - gaze.onset)

    count = numel(eeg.Codes);
    if enabled
        % Simulate a long idle interval. Suppression blocks the heartbeat
        % but allows normal markers. The next idle flip emits only one.
        pres.EEGHeartbeatSuppressed = true;
        WaitSecs(8.05)
        pres.RefreshDisplay;
        assert(numel(eeg.Codes) == count)
        pres.SendRegisteredEvent('SYNC')
        pres.EEGHeartbeatSuppressed = false;
        pres.RefreshDisplay;
        assert(numel(eeg.Codes) == count + 1 && eeg.Codes(end) == 247)
        state = rng;
        WaitSecs(8.05)
        pres.RefreshDisplay;
        assert(isequal(state, rng))
        assert(numel(eeg.Codes) == count + 2 && ismember(eeg.Codes(end), 224:239))
        pres.RefreshDisplay;
        assert(numel(eeg.Codes) == count + 2)
        assert(~any(startsWith(fieldnames(pres.CurrentVariables), 'ev_EEG_HEARTBEAT')))

        % A failed write must never be logged as a successful marker.
        eeg.Confirm = false;
        eeg.LastSuccessfulSend = GetSecs - 9;
        expectError(@() pres.RefreshDisplay(), 'tePresenter:EEGRelayFailure')
    else
        pres.RefreshDisplay;
        assert(numel(eeg.Codes) == count)
    end
    pres.EndSession()
    count = numel(eeg.Codes);
    pres.RefreshDisplay;
    assert(numel(eeg.Codes) == count)

    % Independent check of the persisted records and alignment sequence.
    file = dir(fullfile(folder, '**', 'tracker_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder, file.name), 'tracker');
    log = saved.tracker.Log;
    topics = cellfun(@(r) string(r.topic), log);
    fixations = log(topics == "fixation_log_data");
    assert(numel(fixations) == 4)
    for k = 1:numel(expected)
        row = fixations{k};
        assert(isequaln(row.onset, expected{k}.onset) && row.offset == expected{k}.offset)
        assert(row.skipped == expected{k}.skipped && strcmp(row.reason, expected{k}.reason))
    end
    config = log(topics == "eeg_heartbeat_configuration");
    beats = log(topics == "eeg_heartbeat");
    if enabled
        assert(isscalar(config) && isscalar(beats))
        b = beats{1};
        assert(b.counter == 1 && b.eeg_code == config{1}.sequence(1))
        assert(b.gap_seconds >= 8 && b.write_complete_getsecs >= b.host_before_getsecs)
        assert(b.preceding_flip_getsecs <= b.host_before_getsecs)
        assert(strcmp(b.run_id, config{1}.run_id))
        events = log(topics == "event");
        match = cellfun(@(e) isequal(e.data, b.data), events);
        assert(nnz(match) == 1 && events{match}.timestamp == b.timestamp)
    else
        assert(isempty(config) && isempty(beats))
    end
    fprintf('Saved %d fixation rows and %d heartbeats.\n', numel(fixations), numel(beats))
end

function expectError(action, identifier)
    try
        action()
    catch err
        if ~strcmp(err.identifier, identifier), rethrow(err), end
        return
    end
    error('Expected %s.', identifier)
end
