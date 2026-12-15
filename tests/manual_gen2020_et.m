function manual_gen2020_et(root, folder, smoke, skipVideos, timingHz, skipSpeech, useMetal)
% Run the staged GEN2020 ET registry with synthetic gaze on the laptop.
% root contains private test copies of batteries/gen2020_et and tasks.
% Use a new output directory per session. Do not run on the lab backup.
% Supply timingHz to record timing. In a short test, skipSpeech includes a
% speechpic trial with separate start and image-skip Tab presses.
% useMetal selects the external 100 Hz bench for synchronous gaze responses.

    if nargin < 3, smoke = false; end
    if nargin < 4, skipVideos = false; end
    if nargin < 7, useMetal = false; end
    assert(isempty(Screen('Windows')))
    if useMetal
        assert(isequal(Screen('Screens'),[0 1]) && isequal(timingHz,100))
        displays = teMacRefresh('list');
        assert(ismember([2 0 3440 1440 100],displays,'rows'))
    else
        assert(isequal(Screen('Screens'),0))
    end
    assert(~isfolder(folder))
    mkdir(folder)
    originalPath = path;
    originalRng = rng;
    restore = onCleanup(@() restoreState(originalPath, originalRng));

    % Preserve the lab lists and task versions. Only remap local paths.
    battery = fullfile(root, 'batteries', 'gen2020_et');
    data = load(fullfile(battery, 'gen2020_et.reg.mat'), 'reg');
    reg = teRegistry;
    reg.Lists = data.reg.Lists;
    reg.Paths('data') = folder;
    reg.Paths('gen2020_et') = battery;
    for k = 1:data.reg.Tasks.Count
        name = data.reg.Tasks.Keys{k};
        taskPath = fullfile(root, 'tasks', name);
        reg.Tasks(name) = teTask(taskPath);
        key = [name '_stim'];
        if ismember(key, data.reg.Paths.Keys)
            material = fullfile(taskPath, 'stimuli');
            if strcmp(name, 'emotion'), material = fullfile(material, 'EN'); end
            reg.Paths(key) = material;
        end
    end
    assert(reg.AllPathsValid)
    pres = teGen2020Probe(reg);
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipVideos = skipVideos;
    if nargin >= 6, pres.SkipSpeech = skipSpeech; end
    pres.ProgressFile = fullfile(folder, 'progress.log');
    pres.SkipSyncTests = ~useMetal;
    pres.StampVideoOnSessionStart = false;
    pres.LightPatchEnabled = true;
    pres.LightPatchAutoOff = .150;
    % Keep the lab's limited stimulus area on both configurations.
    if useMetal
        pres.MonitorNumber = 1;
        pres.SetMonitorDiagonal(34,3440,1440,'inches')
        pres.PreviewInWindow = true;
        pres.PreviewScale = .4;
        pres.PreviewFlipMode = 'immediate';
        pres.PreviewMaxFPS = 30;
    else
        pres.SetMonitorDiagonal(24, 16, 9, 'inches')
    end
    pres.SilentMode = true;
    pres.HandleTrialErrors = false;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.WindowLimitSize = [33.7, 27.0];
    pres.WindowLimitEnabled = true;
    pres.OpenWindow
    if useMetal
        % Keep the trial's own draw and decision order. Bound the sound
        % commands so that their cost can be separated from presentation.
        teStartPresentation(pres,'metal',folder,timingHz,2);
        pres.StartTiming(timingHz,fullfile(folder,'timing.mat'),2)
        pres.TracePlayback = true;
    elseif nargin >= 5 && ~isempty(timingHz)
        pres.StartTiming(timingHz, fullfile(folder, 'timing.mat'))
        pres.TracePlayback = smoke;
    end
    pres.EventRelays('log') = teEventRelay_Log(pres);
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.22, .45, .02)
    pres.EyeTracker = tracker;

    % Same media and event definitions as gen2020_start_eye_tracking.
    pres.LoadStim(fullfile(pres.Paths('gap_stim'), 'adult'), [], 'gap')
    pres.LoadStim(pres.Paths('ns_50faces_stim'), [], 'ns_50faces')
    ns_50faces_defineEvents(pres.Events)
    pres.LoadStim(pres.Paths('popout_stim'), [], 'popout')
    pres.LoadStim(fullfile(pres.Paths('popout_stim'), 'music'), [], 'popout')
    pres.LoadStim(pres.Paths('ns_dollhouse_stim'), [], 'ns_dollhouse')
    ns_dollhouse_defineEvents(pres.Events)
    pres.LoadStim(pres.Paths('vissearch_ox_stim'), [], 'vissearch_ox')
    pres.LoadStim(pres.Paths('speechpic_stim'), [], 'speechpic')
    speechpic_defineEvents(pres.Events)
    pres.LoadStim(pres.Paths('emotion_stim'), [], 'emotion')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable('name','ID','makeSubFolders',true)
    pres.Tracker.ID = 'SYNTHETIC_AOI';
    pres.Tracker.AddVariable('name','Battery','makeSubFolders',true)
    pres.Tracker.Battery = 'gen2020_start_eye_tracking';
    assert(pres.Tracker.Valid)
    rng(2020, 'twister')
    pres.Lists('emotion_block').CalculateSampling()
    pres.ResetAllLists()
    pres.ETPosthocCalibrationEnabled = true;
    pres.ETPosthocCalibrationFrequencySecs = 180;
    pres.ETGetEyesAndCalibrate()
    pres.StartSession()
    comp = pres.CompileList('tasks');
    names = cellfun(@(row) row.Task, comp, 'UniformOutput', false);
    disp(unique(names))
    fprintf('COMPILED %d trials\n', numel(comp))
    if smoke
        pres.ETPosthocCalibrationEnabled = false;
        selected = {'gap','vissearch_ox'};
        if skipVideos
            selected = [selected, {'emotion','ns_50faces','ns_dollhouse'}];
        end
        if pres.SkipSpeech, selected{end+1} = 'speechpic'; end
        pres.Total = numel(selected);
        % The saved plan must describe only the trials the checker will see.
        items = zeros(1, pres.Total);
        for k = 1:pres.Total
            item = find(strcmp(names, selected{k}), 1);
            assert(~isempty(item))
            items(k) = item;
        end
        comp = comp(items);
        save(fullfile(folder, 'plan.mat'), 'comp', 'items')
        for k = 1:pres.Total
            pres.ExecuteList('tasks', items(k), 1)
        end
    else
        save(fullfile(folder, 'plan.mat'), 'comp')
        pres.Total = numel(comp);
        pres.ExecuteList('tasks')
    end
    pres.EndSession()
    assert(pres.TrialCount == pres.Total)
    if pres.TracePlayback
        playback = cell2table(pres.Playback,'VariableNames',{'TrialGUID','StartSecs','EndSecs'});
        save(fullfile(folder,'playback.mat'),'playback')
    end
    if skipVideos || pres.SkipSpeech
        % Confirm actual delivery independently of the lab's skipped flag.
        log = pres.Log;
        tab = log(cellfun(@(r) strcmp(r.topic, 'synthetic_tab'), log));
    end
    if pres.SkipSpeech
        expected = nnz(strcmp(names,'speechpic'));
        if smoke, expected = 1; end
        assert(nnz(cellfun(@(r) strcmp(r.data, 'speechpic_trial'), tab)) == expected)
        assert(nnz(cellfun(@(r) strcmp(r.data, 'image_trial'), tab)) == expected)
    end
    if skipVideos
        delivered = nnz(cellfun(@(r) strcmp(r.data, 'video_trial'), tab));
        if smoke
            expected = 3;
        else
            expected = nnz(ismember(names, {'emotion','ns_50faces','ns_dollhouse'}));
        end
        assert(delivered == expected)
    end
    fprintf('COMPLETE %d trials, %d gaze samples\n', pres.TrialCount, size(tracker.Buffer,1))
end

function restoreState(originalPath, originalRng)
    path(originalPath)
    rng(originalRng)
end
