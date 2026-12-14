function rct1_camera_timing(folder, hz, reverseOrder, taskFolder)
% Replay the first Arbaclofen visual steady-state block in a fresh desktop
% session. Keep trial logic, event definitions, image order and timing intact.
% No participant session, EEG device or operator fixation response is needed.

    repo = fileparts(fileparts(mfilename('fullpath')));
    if nargin < 4
        taskFolder = fullfile(getenv('HOME'), 'code', 'Dev', 'stim', ...
            '_packages', 'arbaclofen', 'tasks', 'vis_ss');
    end
    assert(isfolder(taskFolder), 'Supply the vis_ss task folder as the fourth input.')
    addpath(fullfile(repo, 'event_relays'), taskFolder, '-begin')
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')))
    assert(strcmp(which('vis_ss_trial'), fullfile(taskFolder, 'vis_ss_trial.m')))
    assert(isequal(Screen('Screens'), [0 1]) && isempty(Screen('Windows')))
    setup.screen = Screen('Resolution', 1);
    setup.nominalHz = Screen('NominalFrameRate', 1);
    assert(abs(setup.nominalHz - hz) < .2 && setup.screen.width == 3440)
    setup.matlab = version;
    setup.ptb = PsychtoolboxVersion;
    setup.task = which('vis_ss_trial');
    [~, setup.taskVersion] = vis_ss_ver;
    setup.modes = {'blocking', 'immediate'};
    if nargin >= 3 && reverseOrder
        setup.modes = fliplr(setup.modes);
    end
    setup.skipSyncTests = true;
    setup.patchPx = [320 320];

    load(fullfile(taskFolder, 'vis_ss_blocks.mat'), 'vis_ss_blocks')
    order = vis_ss_blocks.Items{1}.Table;
    disp(order)
    assert(all(order.block == 1) && isequal(order.trial, (1:6)'))
    assert(all(strcmp(order.Target, 'vis_ss_trial')))

% Use the battery's preview scale, event relay and keyboard tracker.
% teEyeTracker_keyboard looks for the presenter in the base workspace.

    pres = tePresenter;
    assert(~evalin('base', 'exist(''pres'', ''var'')'))
    assignin('base', 'pres', pres)
    cleanup = onCleanup(@finishReplay);
    pres.FullDebugOutput = false;
    Screen('Preference', 'Verbosity', 3);
    pres.SkipSyncTests = setup.skipSyncTests;
    pres.LightPatchEnabled = true;
    pres.LightPatchSize = setup.patchPx;
    pres.LightPatchPositionPreset = 'bottomleft';
    pres.MonitorNumber = 1;
    pres.SetMonitorDiagonal(34, 3440, 1440, 'inches');
    pres.PreviewScale = .4;
    pres.PreviewPositionPreset = 'bottomleft';
    pres.PreviewInWindow = true;
    pres.DisableKeyboardDuringSession = false;
    pres.SilentMode = true;
    pres.SkipAllFixations = true;
    pres.OpenWindow;
    setup.ifi = pres.TargetFrameTime;
    fprintf('Nominal %.3f Hz, PTB interval %.6f s\n', hz, setup.ifi)
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.EyeTracker = teEyeTracker_keyboard;
    task = teTask(taskFolder);
    pres.Tasks('vis_ss') = task;
    vis_ss_defineEvents(pres.Events)
    for k = 1:height(order)

        name = order.stim{k};
        file = fullfile(folder, name);
        copyfile(fullfile(taskFolder, 'stimuli', name), file)
        pres.LoadStim(file, name, 'vis_ss')
        pres.PrepareStim(pres.Stim(name))

    end

% Show the patch for framing and wait for the recorder. Each trial is
% separated by a dark interval so its optical train can be identified
% independently of any computer or phone clock offset.

    pres.BackColour = [20 20 20];
    pres.LightPatchAutoOff = 180;
    pres.LightPatchOn
    pres.RefreshDisplay;
    fprintf('READY FOR CAMERA\n')
    deadline = GetSecs + 150;
    while ~isfile(fullfile(folder, 'recording'))

        assert(GetSecs < deadline, 'Camera did not start.')
        WaitSecs(.05);

    end
    pres.LightPatchAutoOff = .015;
    WaitSecs(.1);
    pres.RefreshDisplay;
    WaitSecs(1);

    N = height(order) * numel(setup.modes);
    trials = cell(N, 1);
    timings = cell(N, 1);
    for k = 1:N

        row = mod(k-1, height(order)) + 1;
        mode = setup.modes{ceil(k / height(order))};
        pres.PreviewFlipMode = mode;
        vars = table2struct(order(row, :));
        fprintf('Trial %d/%d %s %d Hz\n', k, N, mode, vars.freq)
        pres.ClearTiming
        pres.Animating = true;
        trials{k} = vis_ss_trial(pres, vars, task);
        pres.Animating = false;
        t = pres.TimingData;
        t.TrialNumber = repmat(k, height(t), 1);
        t.Mode = repmat(string(mode), height(t), 1);
        t.Hz = repmat(vars.freq, height(t), 1);
        timings{k} = t;
        pres.EventRelays('log').Flush
        fprintf('Frames %d, white %d, icon %d\n', height(t), ...
            nnz(t.LightPatchWhite), nnz(t.BufferedStimuli))
        assert(~trials{k}.skipped && any(t.BufferedStimuli))
        WaitSecs(.1);
        pres.RefreshDisplay;
        WaitSecs(.65);

    end
    fprintf('END OF STIMULI\n')
    log = pres.Log;
    pres.CloseWindow
    save(fullfile(folder, 'trials.mat'), 'setup','order','trials','timings','log')
    frames = teFrameTiming(vertcat(timings{:}), hz);
    writetable(frames, fullfile(folder, 'frames.csv'))
    events = log(cellfun(@(e) strcmp(e.topic, 'event'), log));
    names = cellfun(@(e) string(e.data), events);
    times = cellfun(@(e) e.timestamp, events);
    writetable(table(names(:), times(:), 'VariableNames', {'Event','Time'}), ...
        fullfile(folder, 'events.csv'))
    fprintf('SAVED %d frames\n', height(frames))

end

function finishReplay
% Release the two windows if the task stops early.

    Priority(0);
    Screen('CloseAll');
    ShowCursor;
    evalin('base', 'clear pres')

end
