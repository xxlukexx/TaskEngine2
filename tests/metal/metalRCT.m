function metalRCT(folder, queued, camera, trialCount, taskSource)
% Test the first Arbaclofen block on the external display with log events.
% Supply the companion vis_ss directory for v1. Omit it to reproduce the
% original comparison between the package and its staged animation loop.
    hz = 100;
    if nargin < 4, trialCount = 6; end
    assert(ismember(trialCount,1:6))
    repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    oldPath = path;
    restorePath = onCleanup(@() path(oldPath));
    taskFolder = fullfile(getenv('HOME'), 'code', 'Dev', 'stim', ...
        '_packages', 'arbaclofen', 'tasks', 'vis_ss');
    assert(isfolder(taskFolder))
    if nargin < 5
        taskSource = taskFolder;
    else
        assert(queued && isfolder(taskSource))
    end
    addpath(fullfile(repo, 'event_relays'), taskSource, '-begin')
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')))
    assert(strcmp(which('vis_ss_trial'), fullfile(taskSource, 'vis_ss_trial.m')))
    assert(isequal(Screen('Screens'), [0 1]) && isempty(Screen('Windows')))
    setup.screen = Screen('Resolution', 1);
    setup.nominalHz = Screen('NominalFrameRate', 1);
    assert(abs(setup.nominalHz - hz) < .2 && setup.screen.width == 3440)
    setup.matlab = version;
    setup.ptb = PsychtoolboxVersion;
    setup.task = which('vis_ss_trial');
    [~, setup.taskVersion] = vis_ss_ver;
    setup.skipSyncTests = false;
    setup.queued = queued;
    if queued && nargin < 5
        staged = teStageRCTFlicker(setup.task,folder);
    end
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
    cleanup = onCleanup(@() finishReplay(pres));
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
    pres.PreviewMaxFPS = 30;
    pres.PreviewFlipMode = 'immediate';
    pres.OpenWindow;
    pres.StartMetal(fullfile(folder,'native'))
    setup.ifi = pres.TargetFrameTime;
    fprintf('Nominal %.3f Hz, PTB interval %.6f s\n', hz, setup.ifi)
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.EyeTracker = teEyeTracker_keyboard;
    task = teTask(taskSource);
    pres.Tasks('vis_ss') = task;
    % teTask prepends its own directory. Bind and check the actual function
    % only after task registration, then retain that handle for every row.
    if queued && nargin < 5
        addpath(folder,'-begin')
        clear vis_ss_trial
        setup.executed = staged;
    else
        setup.executed = setup.task;
    end
    trialFunction = @vis_ss_trial;
    resolved = functions(trialFunction);
    assert(strcmp(resolved.file,setup.executed))
    setup.source = teSourceVersion(fileparts(resolved.file),{'vis_ss_trial.m'});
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
    fclose(fopen(fullfile(folder,'ready'),'w'));
    deadline = GetSecs + 150;
    while camera && ~isfile(fullfile(folder, 'go'))

        assert(GetSecs < deadline, 'Camera did not start.')
        WaitSecs(.05);

    end
    pres.LightPatchAutoOff = .015;
    WaitSecs(.1);
    pres.RefreshDisplay;
    WaitSecs(1);

    trials = cell(trialCount, 1);
    pres.StartTiming(hz,fullfile(folder,'timing.mat'),2)
    WaitSecs(.15);
    for k = 1:trialCount
        vars = table2struct(order(k, :));
        fprintf('Trial %d/%d %d Hz\n', k, trialCount, vars.freq)
        fclose(fopen(fullfile(folder,sprintf('block%d',k)),'w'));
        pres.ClearTiming
        pres.Animating = true;
        before = pres.PresentationClock.Count;
        trials{k} = trialFunction(pres, vars, task);
        if queued, assert(pres.PresentationClock.Count - before >= 502), end
        pres.Animating = false;
        pres.EventRelays('log').Flush
        assert(~trials{k}.skipped)
        WaitSecs(.1);
        pres.RefreshDisplay;
        WaitSecs(.65);

    end
    fprintf('END OF STIMULI\n')
    fclose(fopen(fullfile(folder,'finished'),'w'));
    pres.StopTiming()
    log = pres.Log;
    save(fullfile(folder,'trials.mat'), 'setup','order','trials','log')
    [~,frames,dispatch,q] = teReviewTiming(fullfile(folder,'timing.mat'));
    disp(q)
    data = load(fullfile(folder,'timing.mat'),'refresh','events');
    writetable(data.events,fullfile(folder,'dispatch.csv'))
    writetable(data.refresh,fullfile(folder,'clock.csv'))
    writetable(frames, fullfile(folder,'frames.csv'))
    if queued
        stimulus = startsWith(string(dispatch.Event),{'ICON_','FLICKER_'});
        expected = sum(2 + 10 * order.freq(1:trialCount));
        assert(nnz(stimulus)==expected && all(isfinite(dispatch.Presentation(stimulus))))
        assert(nnz(diff(frames.LightPatchWhite)>0)==5*sum(order.freq(1:trialCount)))
    end
    events = log(cellfun(@(e) strcmp(e.topic, 'event'), log));
    names = cellfun(@(e) string(e.data), events);
    times = cellfun(@(e) e.timestamp, events);
    writetable(table(names(:), times(:), 'VariableNames', {'Event','Time'}), ...
        fullfile(folder, 'events.csv'))
    fprintf('SAVED %d frames\n', height(frames))

end

function finishReplay(pres)
% Release the two windows if the task stops early.

    pres.Shutdown()
    evalin('base', 'clear pres')

end
