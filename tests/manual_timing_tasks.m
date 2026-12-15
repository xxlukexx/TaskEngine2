function manual_timing_tasks(tasks, materials, folder, mode, flickerTrials)
% Exercise shared task functions on a private internal-panel session.
% tasks contains the TaskEngineTasks sources. materials is the master task
% tree. Copy each stimulus before loading so TE never writes a source cache.

    % A positive count repeats only the icon trial in the same windows.
    if nargin < 5, flickerTrials = 0; end
    validateattributes(flickerTrials,{'double'},{'scalar','integer','nonnegative','finite'})
    flickerOnly = flickerTrials > 0;
    % Older teStim builds the cache name by character concatenation.
    tasks = char(tasks);
    materials = char(materials);
    folder = char(folder);
    mode = validatestring(mode, {'reference','monitor','scheduled','delayed'});
    assert(isequal(Screen('Screens'),0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    previousPath = path;
    previousRng = rng;
    restore = onCleanup(@() restoreState(previousPath,previousRng));
    pres = teTimingProbe;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.SkipAllFixations = true;
    pres.StampVideoOnSessionStart = false;
    pres.HandleTrialErrors = false;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.LightPatchEnabled = true;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_timing';
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.ScheduleFlicker = ismember(mode,{'scheduled','delayed'});
    names = {'image','vis_ss','face_ssvep','fasterp','ns_cont'};
    if pres.ScheduleFlicker || flickerOnly
        names = {'vis_ss'};
        if strcmp(mode,'delayed'), pres.StallFrame = 20; end
    end

    % Keep each list's input columns specific to that task.
    for k = 1:numel(names)
        name = names{k};
        source = fullfile(tasks,name);
        pres.Tasks(name) = teTask(source);
        target = [name '_trial'];
        assert(strcmp(which(target),fullfile(source,[target '.m'])))
        list = teList;
        row = list.Table;
        row.Task = {name};
        row.Target = {target};
        switch name
            case 'image'
                row.Key = {'still.png'};
                row.Duration = .4;
                row.Fixation = false;
            case 'vis_ss'
                vis_ss_defineEvents(pres.Events)
                row.Stim = {'img_vis_ss_00001.png'};
                row.Trial = 2;
                row.Duration = 2;
                row.Freq = 15;
            case 'face_ssvep'
                face_ssvep_defineEvents(pres.Events)
                row.Site = {'India_STREAM'};
                row.Stim_Type_Left = {'face'};
                row.Fs_Left = 6;
                row.Fs_Right = 7.5;
                row.Stim_Dur = 2;
                row.Event_Onset = {'FACE_SSVEP_FACE_LEFT6HZ_CAR_RIGHT7.5HZ'};
                row.Event_Offset = {'FACE_SSVEP_TRIALOFFSET'};
            case 'fasterp'
                fasterp_defineEvents(pres.Events)
                row.TrialType = {'checkerboard'};
                row.Orientation = {'upright'};
            case 'ns_cont'
                row.Contingency = 100;
                row.TrialType = {'reward'};
                row.RewardType = 1;
                row.BgColour = {[40 40 40]};
        end
        list.Table = row;
        pres.Lists(name) = list;
    end

    pres.OpenWindow
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.22,.45,.02)
    pres.EyeTracker = tracker;
    if ~strcmp(mode,'reference')
        hz = Screen('NominalFrameRate',0);
        pres.StartTiming(hz,fullfile(folder,'timing.mat'))
    end
    icon = 'img_vis_ss_00001.png';
    loadCopy('vis_ss',icon,icon)
    if ~pres.ScheduleFlicker && ~flickerOnly
        loadCopy('image',fullfile(materials,'vis_ss','stimuli',icon),'still.png')
        for k = 1:3
            face = sprintf('IN_F_%02d.png',k);
            car = sprintf('Car_%02d.png',k);
            loadCopy('face_ssvep',face,face)
            loadCopy('face_ssvep',car,car)
        end
        loadCopy('fasterp','cb_BW_4.png','cb_BW_4.png')
        song = 'song_fasterp_00001.wav';
        loadCopy('fasterp',fullfile('songs',song),song)
        for k = 1:4
            ball = sprintf('ns_cont_ball_ss1_%05d.png',k);
            loadCopy('ns_cont',fullfile('child',ball),ball)
        end
        loadCopy('ns_cont','ns_cont_fix.png','ns_cont_fix.png')
        loadCopy('ns_cont','ns_cont_rew_ss1.wav','ns_cont_rew_ss1.wav')
    end

    pres.StartSession()
    rng(2020,'twister')
    if flickerOnly, names = repmat(names,1,flickerTrials); end
    for k = 1:numel(names)
        fprintf('Running %d/%d %s\n', k, numel(names), names{k})
        pres.Deadline = GetSecs + 35;
        pres.ExecuteList(names{k})
        if pres.ScheduleFlicker
            pres.PresentationClock.EndSequence()
        end
    end
    pres.Deadline = inf;
    frames = pres.TimingData;
    save(fullfile(folder,'frames.mat'),'frames')
    pres.EndSession()

    function loadCopy(task, relative, key)
        sourceFile = fullfile(materials, task, 'stimuli', relative);
        if startsWith(relative, filesep), sourceFile = relative; end
        file = fullfile(folder,key);
        copyfile(sourceFile,file)
        pres.LoadStim(file,key,task)
    end
end

function restoreState(originalPath, previousRng)
    path(originalPath)
    rng(previousRng)
end
