function manual_resource_session(folder, flushRelay)
% Save a small synthetic session on the internal panel for before/after checks.
% Start a fresh MATLAB desktop and run startTaskEngineDev first.

    if nargin < 2, flushRelay = true; end
    initialPriority = Priority;
    initialVRAM = Screen('Preference', 'ConserveVRAM');
    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    cleanup = onCleanup(@() restoreDesktop(initialPriority));
    resolution = Screen('Resolution', 0);
    pres = tePresenter;
    keyboard = pres.ActiveKeyboard;
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic';
    assert(pres.Tracker.Valid)
    pres.Lists('fixture') = teList;
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.StampVideoOnSessionStart = false;
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.OpenWindow
    fprintf('SETUP windows %d, keyboard %d\n', numel(Screen('Windows')), pres.ActiveKeyboard)
    pres.StartSession

    % Supply known values to test the saved tracker, log relay and timing table.
    pres.ClearTiming
    pres.Animating = true;
    for trial = 1:3
        pres.SendRegisteredEvent('GC_FIXATION_ONSET', 100 + trial)
        for frame = 1:20
            x = 2 + frame / 5;
            pres.DrawStim('et_face_both', [x 3 x+6 9])
            pres.RefreshDisplay;
        end
        pres.AddLog('topic', 'trial_log_data', 'source', 'fixture', ...
            'trialguid', sprintf('synthetic-%d', trial), 'trial', trial, ...
            'response', mod(trial, 2), 'samples', [trial nan trial+1])
        pres.SendRegisteredEvent('GC_FIXATION_OFFSET', 200 + trial)
    end
    pres.Animating = false;
    frames = pres.TimingData;
    trackerFile = pres.Tracker.Path_Tracker;
    % Keep the explicit flush as a reference for earlier TE revisions.
    if flushRelay, pres.EventRelays('log').Flush(), end
    pres.EndSession
    finalLog = pres.Log;
    pres.Shutdown
    assert(isempty(Screen('Windows')))
    assert(~KbQueueReserve(3, 2, keyboard))
    assert(Priority == initialPriority)
    assert(Screen('Preference', 'ConserveVRAM') == initialVRAM)
    saved = load(trackerFile, 'tracker');
    tracker = saved.tracker;
    fprintf('TRACKER %s, %d rows, %d frames\n', class(tracker), numel(tracker.Log), height(frames))
    assert(nnz(cellfun(@(e) strcmp(e.topic,'trial_log_data'), tracker.Log)) == 3)
    assert(isequaln(tracker.Log, finalLog))
    isEvent = cellfun(@(row) strcmp(row.topic, 'event'), tracker.Log);
    events = tracker.Log(isEvent);
    assert(numel(events) == 7 && strcmp(events{1}.data, 'SYNC'))
    for trial = 1:3
        onset = events{2 * trial};
        offset = events{2 * trial + 1};
        assert(strcmp(onset.data, 'GC_FIXATION_ONSET') && onset.timestamp == 100 + trial)
        assert(strcmp(offset.data, 'GC_FIXATION_OFFSET') && offset.timestamp == 200 + trial)
    end
    save(fullfile(folder,'measurements.mat'), 'trackerFile', 'frames')
    writetable(frames, fullfile(folder,'frames.csv'))
end

function restoreDesktop(initialPriority)
    diary off
    ListenChar(0)
    Priority(initialPriority)
    Screen('CloseAll')
end
