function manual_gaze_replay(folder, recordTiming)
% Test keyboard and gaze responses to the same flip on the internal panel.
% Supply a new folder outside study data. No real input is needed.

    if nargin < 2, recordTiming = false; end
    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    checkSession(fullfile(folder, 'full'), false, recordTiming)
    checkSession(fullfile(folder, 'limited'), true, recordTiming)
end

function checkSession(folder, limited, recordTiming)
% Set window limits before opening the window and starting a session.

    mkdir(folder)
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_gaze';
    pres.Lists('fixture') = teList;
    pres.StampVideoOnSessionStart = false;
    % Only the response logic and saved data are under test here.
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    resolution = Screen('Resolution', 0);
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.WindowLimitSize = pres.MonitorSize / 2;
    pres.WindowLimitEnabled = limited;
    pres.OpenWindow
    tracker = teEyeTracker_replay(60);
    pres.EyeTracker = tracker;
    pres.ETGetEyesAndCalibrate()
    left = teAOI([0 0 .3 1]);
    right = teAOI([.7 0 1 1]);
    tracker.AOIs('left') = left;
    tracker.AOIs('right') = right;
    if recordTiming
        pres.StartTiming(Screen('NominalFrameRate',0),fullfile(folder,'timing.mat'))
    end
    pres.StartSession

    % The first and last positions enter the targets only with limits on.
    % Include missing gaze between them and an operator key to ignore.
    seconds = [0; .05; .10; .15; .20];
    x = [.375; .375; nan; .625; .625];
    y = [.5; .5; nan; .5; .5];
    samples = table(seconds, x, y);
    role = ["operator"; "participant"; "participant"];
    key = ["Tab"; "f"; "f"];
    down = logical([1; 1; 0]);
    seconds = [.05; .15; .2];
    events = table(seconds, role, key, down);
    for trial = 1:2
        pres.SwitchKeyboard('participant')
        pres.KeyFlush
        [~, flip] = pres.RefreshDisplay;
        tracker.StartReplay(samples, flip);
        pres.StartKeyboardReplay(events, flip);

        % Delay one update deliberately. Both sources must deliver the
        % scheduled times even when the whole response falls between frames.
        WaitSecs('UntilTime', flip + .24);
        pres.RefreshDisplay;
        [pressed, pressTime] = pres.KeyPressed('f');
        [released, releaseTime] = pres.KeyReleased('f');
        assert(pressed && released && ~pres.KeyPressed('Tab'))
        assert(pressTime == flip + .15 && releaseTime == flip + .20)
        assert(tracker.Finished && right.Hit == limited)
        assert(~left.Hit)
        rows = (trial - 1) * height(samples) + (1:height(samples));
        times = tracker.Buffer(rows, 1);
        clock = tracker.Notepad.Replay(trial);
        assert(clock.GetSecs == flip && isequal(times, clock.TESeconds + samples.seconds))
        assert(abs(times(4) - clock.TESeconds - (pressTime - flip)) < 1e-6)
        pres.KeyFlush
        assert(~pres.KeyPressed() && ~pres.KeyReleased())
        pres.SwitchKeyboard('operator')
        pres.StopKeyboardReplay()
        fprintf('CHECK trial %d, five samples, response %.3f s, right hit %d\n', ...
            trial, pressTime - flip, right.Hit)
    end

    % Check the online decisions against the saved coordinates and timestamps.
    if limited
        x = [.25; .25; nan; .75; .75];
    end
    expectedX = [x; x];
    gaze = tracker.GetGaze();
    assert(isequal(isnan(gaze(:, 2)), isnan(expectedX)))
    assert(all(abs(gaze(~isnan(expectedX), 2) - expectedX(~isnan(expectedX))) < 1e-12))
    assert(isequal(left.Buffer.InAOI, double(expectedX <= .3)))
    assert(isequal(right.Buffer.InAOI, double(expectedX >= .7)))
    assert(isequal(left.Buffer.Time, right.Buffer.Time, gaze(:, 1)))
    assert(isequal(left.Buffer.Valid, double(~isnan(expectedX))))
    trackerFile = pres.Tracker.Path_Tracker;
    gazeFile = pres.Tracker.Path_EyeTracker;
    pres.EndSession
    if recordTiming
        % The delayed updates deliver the last due observation in each
        % trace. The first observation after a gap must not be invented.
        recording = load(fullfile(folder,'timing.mat'),'frames');
        frames = recording.frames;
        delivered = frames.DeliveredSampleTE;
        assert(all(ismember(gaze([5 10],1),delivered)))
        assert(all(ismember(delivered(isfinite(delivered)),gaze(:,1))))
        assert(all(isfinite(frames.PollEndSecs(isfinite(delivered)))))
    end
    saved = load(gazeFile, 'eyetracker');
    data = saved.eyetracker;
    if isa(data, 'uint8')
        data = getArrayFromByteStream(data);
    end
    assert(strcmp(data.TrackerType, 'replay') && isequaln(data.Buffer, gaze))
    assert(isequal(data.Notepad.Replay, tracker.Notepad.Replay))
    assert(isequaln(data.AOIs('right').Buffer, right.Buffer))
    saved = load(trackerFile, 'tracker');
    log = saved.tracker.Log;
    assert(nnz(cellfun(@(r) strcmp(r.topic, 'gaze_replay'), log)) == 1)
    assert(nnz(cellfun(@(r) strcmp(r.topic, 'keyboard_replay'), log)) == 4)
    fprintf('CHECK saved gaze, AOIs, clock origins and synthetic log markers matched\n')
end
