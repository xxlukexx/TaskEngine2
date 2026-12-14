function manual_keyboard_replay(folder)
% Run a synthetic keyboard session on the development Mac's internal panel.
% Use a new folder outside the study data. Keep the keyboard idle.

    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    device = pres.ActiveKeyboard;
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_keyboard';
    pres.Lists('fixture') = teList;
    pres.StampVideoOnSessionStart = false;
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    resolution = Screen('Resolution', 0);
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.OpenWindow

    % Check the real device and the session guard on operator commands.
    pres.KeyFlush
    pres.KeyUpdate
    assert(~pres.KeyPressed() && ~pres.KeyReleased())
    pres.SwitchKeyboard('operator')
    pres.StartKeyboardReplay(transitions("operator", "p", true));
    pres.KeyUpdate
    assert(pres.KeyPressed('p') && ~pres.PauseRequested)
    pres.StopKeyboardReplay()
    assert(~pres.KeyPressed())
    pres.StartSession

    % A normal refresh reads the queue. A noKeyUpdate frame leaves it alone.
    pres.SwitchKeyboard('participant')
    assert(pres.ActiveKeyboard == device)
    events = transitions(["operator"; "participant"], ["Tab"; "f"], [true; true]);
    start = pres.StartKeyboardReplay(events, GetSecs - .25);
    pres.RefreshDisplay('noKeyUpdate');
    assert(~pres.KeyPressed())
    pres.RefreshDisplay;
    before = GetSecs;
    [pressed, when, age] = pres.KeyPressed('f');
    assert(pressed && when == start && before - start <= age && age <= GetSecs - start)
    assert(pres.KeyPressed() && ~pres.KeyPressed('Tab') && ~pres.KeyReleased())
    assert(pres.KeyHeld('f') && pres.KeyPressed('f'))
    pres.KeyUpdate
    assert(~pres.KeyPressed() && pres.KeyHeld('f'))
    pres.KeyFlush
    assert(pres.KeyHeld('f'))
    pres.StopKeyboardReplay()
    fprintf('CHECK role, noKeyUpdate, press age %.4f s and held state\n', age)

    % Check a release by itself, including the any-key query.
    start = pres.StartKeyboardReplay(transitions("participant", "f", false));
    pres.KeyUpdate
    [released, when, age] = pres.KeyReleased('f');
    assert(released && when == start && age >= 0 && age <= GetSecs - start)
    assert(pres.KeyReleased() && ~pres.KeyPressed() && ~pres.KeyHeld('f'))
    pres.SwitchKeyboard('operator')
    assert(~pres.KeyReleased())
    pres.StopKeyboardReplay()

    % Flush a pending command, then toggle pause on and off in separate polls.
    pauseKey = transitions("operator", "p", true);
    pres.StartKeyboardReplay(pauseKey);
    pres.KeyFlush
    pres.KeyUpdate
    assert(~pres.PauseRequested)
    pres.StopKeyboardReplay()
    for expected = [true false]
        pres.StartKeyboardReplay(pauseKey);
        pres.KeyUpdate
        assert(pres.PauseRequested == expected)
        pres.StopKeyboardReplay()
    end
    fprintf('CHECK release, switch, flush and pause commands\n')

    % Skip several polls across both edges of a Space hold. Every synthetic
    % gaze sample should reflect the state at its own scheduled time.
    pres.SwitchKeyboard('participant')
    tracker = teEyeTracker_keyboard(pres);
    pres.EyeTracker = tracker;
    tracker.Update
    area = teAOI([0 0 1 1]);
    tracker.AOIs('screen') = area;
    events = transitions(["participant"; "participant"], ["Space"; "Space"], [true; false]);
    events.seconds = [.05; .16];
    start = pres.StartKeyboardReplay(events);
    WaitSecs('UntilTime', start + .23);
    pres.RefreshDisplay;
    assert(pres.KeyPressed('Space') && pres.KeyReleased('Space') && ~pres.KeyHeld('Space'))
    gaze = tracker.GetGaze();
    relative = teGetSecs(gaze(:, 1), 'reverse') - start;
    held = relative > .051 & relative < .159;
    released = relative > .161;
    assert(nnz(held) >= 5 && nnz(released) >= 3)
    assert(all(gaze(held, [2 3 17 18]) == .5, 'all'))
    assert(all(isnan(gaze(released, [2 3 17 18])), 'all'))
    assert(isequal(gaze(:, 1), gaze(1, 1) + (0:size(gaze, 1)-1)' / 60))
    assert(isequal(gaze(:, 1), area.Buffer.Time))
    fprintf('CHECK %d gaze samples, %d held and %d released away from edges\n', ...
        size(gaze, 1), nnz(held), nnz(released))
    pres.StopKeyboardReplay()

    % Preserve the two separate quit requests and verify the saved markers.
    pres.SwitchKeyboard('operator')
    quitKey = transitions(["operator"; "operator"; "operator"], ...
        ["q"; "q"; "q"], logical([1; 0; 1]));
    quitKey.seconds = [0; .05; .4];
    start = pres.StartKeyboardReplay(quitKey);
    pres.KeyUpdate
    assert(pres.KeyPressed('q') && ~pres.ExitTrialNow)
    WaitSecs('UntilTime', start + .41);
    pres.KeyUpdate
    assert(pres.ExitTrialNow)
    trackerFile = pres.Tracker.Path_Tracker;
    pres.EndSession
    assert(~pres.KeyPressed())
    saved = load(trackerFile, 'tracker');
    rows = saved.tracker.Log;
    replay = rows(cellfun(@(r) strcmp(r.topic, 'keyboard_replay'), rows));
    assert(numel(replay) == 16)
    assert(all(cellfun(@(r) strcmp(r.data, 'synthetic_onset'), replay(1:2:end))))
    assert(all(cellfun(@(r) strcmp(r.data, 'synthetic_offset'), replay(2:2:end))))
    assert(isequaln(rows, pres.Log))
    fprintf('CHECK double quit and %d replay log rows in saved session\n', numel(replay))
end

function events = transitions(role, key, down)
% By default all keys in a group change state together at replay onset.

    seconds = zeros(numel(key), 1);
    events = table(seconds, role, key, down);
end
