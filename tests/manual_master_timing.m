function report = manual_master_timing(root, folder, hz, selection, screen, displayID, strict, mode)
% Exercise one representative entry per included master task. Keep the
% source tree read-only. Choose isolated or shared presentation.
% Supply a new folder, intended refresh rate and optional task names.
% On two displays explicitly identify the PTB screen and Core Graphics ID.

    if nargin < 4, selection = []; end
    if nargin < 5, screen = 0; end
    if nargin < 6, displayID = []; end
    if nargin < 7, strict = screen ~= 0; end
    if nargin < 8, mode = 'isolated'; end
    mode = validatestring(mode,{'isolated','battery','metal','rct1'});
    battery = ~strcmp(mode,'isolated');
    root = char(root);
    folder = char(folder);
    validateattributes(hz,{'double'},{'scalar','finite','positive'})
    assert(~isfolder(folder),'Use a new output directory.')
    if ismac
        assert(startsWith(root,'/') && startsWith(folder,'/'),'Supply absolute paths.')
    end
    % Use the original battery order, including repeated task switches.
    schedule = table;
    if strcmp(mode,'rct1')
        study = load(fullfile(fileparts(root),'batteries','arbaclofen','arbaclofen_task_list.mat'),'tasks');
        schedule = study.tasks.Table;
        assert(all(schedule.Enabled) && height(schedule)==23)
        if isempty(selection), selection = 1:height(schedule); end
        schedule = schedule(selection,:);
        selection = string(schedule.Task);
    end
    report = master_timing_plan(root,selection);
    if ~battery
        assert(numel(unique(report.Task))==height(report), ...
            'Use battery mode to request repeated tasks.')
    end
    screens = Screen('Screens');
    assert(screen == max(screens),'Specify the participant screen explicitly when adding a display.')
    if numel(screens)>1 && ismac
        assert(isscalar(displayID),'Identify the participant Core Graphics display first.')
        displays = teMacRefresh('list');
        assert(ismember(displayID,displays(:,1)),'That display is not active.')
    end
    assert(isempty(Screen('Windows')) && PsychPortAudio('GetOpenDeviceCount')==0)
    assert(~isfile(folder),'Output path is already a file.')
    mkdir(folder)
    save(fullfile(folder,'setup.mat'),'root','hz','screen','displayID','strict','screens','mode','selection')
    report.Folder = strings(height(report),1);
    report.Note = strings(height(report),1);
    measures = {'Rows','Events','Calls','Targets','Long','Short','MedianMs', ...
        'P99Ms','MaxMs','PreviewCalls','MovieFrames','TabPolls','IconHz', ...
        'TotalCalls','ClockGaps','ClockMedianMs','LinkedEvents','TimedEvents', ...
        'MissedEstimate','PatchCalls','Pairs','FirstCycleMs','CyclesOutside','AfterFirstHz'};
    for k = 1:numel(measures)
        report.(measures{k}) = nan(height(report),1);
    end
    report.Quality = strings(height(report),1);
    report.Inputs = strings(height(report),1);
    report.Inputs(report.Task=="et_hab") = "Staged keyboard observer with replayed Space";
    report.Inputs(report.Task=="consat") = "Staged prompts, global presenter and one repetition";
    report.Inputs(report.Task=="singing") = "Simulated EEG sync and log relay";
    report.Inputs(report.Task=="tactgate") = "Offline tactor";
    report.Inputs(report.Task=="speechpic") = "Latched replay Tab at prompt";
    file = fullfile(folder,'report.csv');
    writetable(report,file)

    % The battery keeps the presenter, both windows and the replay tracker
    % alive across lists. The isolated mode retains the cold-start checks.
    runs = find(report.Status=="pending");
    if isempty(runs), return, end
    pres = [];
    if battery
        pres = teMasterTimingProbe;
        shutdown = onCleanup(@() closeSession(pres));
        configurePresenter(pres,folder,screen,strict)
        if strcmp(mode,'rct1')
            pres.SetMonitorDiagonal(34,3440,1440,'inches')
            pres.LightPatchSize = [320 320];
        end
        openDisplay(pres)
        if ismember(mode,{'metal','rct1'})
            result = teStartPresentation(pres,'metal',folder,hz,displayID);
            assert(~result.queueWarning, 'Queued preflight failed. Inspect preflightReview.mat.')
        elseif strict
            preflight(pres,folder,hz,displayID)
        end
        defaults.events = pres.Events;
        defaults.stimKeys = pres.Stim.Keys;
        defaults.background = pres.BackColour;
        defaults.patchDuration = pres.LightPatchAutoOff;
        pres.StartSession()
        % SYNC belongs to the session, outside the first block's log range.
        pres.EventRelays('log').Flush()
    elseif strict && any(report.Task(runs)~="oddball")
        checkDisplay(folder,hz,screen,displayID)
    end

    for k = 1:numel(runs)
        row = runs(k);
        name = char(report.Task(row));
        target = char(report.Target(row));
        report.Folder(row) = string(name);
        listName = name;
        if battery
            report.Folder(row) = fullfile(sprintf('%03d',k),name);
            listName = sprintf('block%03d_%s',k,name);
            pres.Events = teEventCollection;
            for j = 1:defaults.events.Count
                pres.Events(defaults.events.Keys{j}) = defaults.events.Items{j};
            end
        end
        run = fullfile(folder,char(report.Folder(row)));
        mkdir(run)
        progress = fopen(fullfile(folder,'progress.log'),'a','n','UTF-8');
        fprintf(progress,'Task %d/%d %s\n',k,numel(runs),name);
        fclose(progress);
        interrupted = false;
        try
            block = table;
            if ~isempty(schedule), block = schedule(k,:); end
            trialLog = runTrial(root,run,name,target,hz,screen,displayID,strict,pres,listName,block);
            if strcmp(name,'oddball')
                report.Status(row) = "helper only";
                report.Note(row) = "Called the video chooser. No trial is defined.";
            else
                [result,summary,q,intervals,cycles] = review_master_trial(run,report(row,:),hz,trialLog);
                report(row,:) = result;
                save(fullfile(run,'review.mat'),'summary','q','intervals')
                if ~isempty(cycles), writetable(cycles,fullfile(run,'cycles.csv')), end
            end
        catch err
            interrupted = strcmp(err.identifier,'TE:BatteryInterrupted') || ...
                (ismember(mode,{'metal','rct1'}) && startsWith(err.identifier,{'teMetal:','teSequence:','tePresenter:EEGRelayFailure'}));
            if battery && ~isempty(pres.PresentationClock)
                pres.StopTiming()
            end
            report.Status(row) = "failed";
            report.Note(row) = string(err.identifier) + " " + string(err.message);
            if isfile(fullfile(run,'timing.mat'))
                try
                    report(row,:) = review_master_trial(run,report(row,:),hz);
                catch reviewError
                    report.Note(row) = report.Note(row) + " Partial timing review failed. " + ...
                        string(reviewError.message);
                end
            end
            details = getReport(err,'extended','hyperlinks','off');
            fid = fopen(fullfile(run,'error.txt'),'w','n','UTF-8');
            fprintf(fid,'%s\n',details);
            fclose(fid);
            fprintf('%s failed. %s\n',name,err.message)
        end
        writetable(report,file)
        if battery
            if pres.ExitTrialNow || interrupted
                report.Status(report.Status=="pending") = "not run";
                writetable(report,file)
                break
            end
            finishBlock(pres,defaults)
        end
    end
    if battery
        pres.EndSession()
    end
end

function checkDisplay(folder,hz,screen,displayID)
    pres = tePresenter('adult');
    cleanup = onCleanup(@() pres.Shutdown());
    assert(pres.MonitorNumber == screen)
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.OpenWindow
    preflight(pres,folder,hz,displayID)
end

function preflight(pres,folder,hz,displayID)
    result = teCheckPresentation(pres,hz,fullfile(folder,'preflight.mat'),300,displayID);
    save(fullfile(folder,'preflightReview.mat'),'result')
end

function configurePresenter(pres,folder,screen,strict)
    assert(pres.MonitorNumber == screen)
    pres.SkipSyncTests = ~strict;
    pres.SilentMode = true;
    pres.HandleTrialErrors = false;
    pres.StampVideoOnSessionStart = false;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.LightPatchEnabled = true;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_master';
    pres.EventRelays('log') = teEventRelay_Log(pres);
end

function openDisplay(pres)
    pres.OpenWindow
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.22,.45,.02)
    pres.EyeTracker = tracker;
end

function trialLog = runTrial(root,run,name,target,hz,screen,displayID,strict,pres,listName,block)
% Use real task code and private copies of the media to avoid writing TE
% stimulus caches next to shared originals. Restore paths after every task.
    previousPath = path;
    previousRng = rng;
    restore = onCleanup(@() restoreState(previousPath,previousRng));
    rng(2020,'twister')
    source = fullfile(root,name);
    stage = fullfile(run,'source',name);
    mkdir(stage)
    % RCT1 supplies study materials and trial order. Use the maintained
    % task implementation for every battery, including queued VSSR.
    copyfile(fullfile(source,'*.m'),stage)
    if strcmp(name,'vis_ss')
        clear vis_ss_trial vis_ss_defineEvents
    end
    for helper = {'image','video'}
        if ~strcmp(helper{1},name)
            addpath(fullfile(root,helper{1}))
        end
    end
    addpath(stage)
    for helper = {'image','video'}
        taskDir = fullfile(root,helper{1});
        if strcmp(name,helper{1}), taskDir = stage; end
        trial = [helper{1} '_trial'];
        assert(strcmp(which(trial),fullfile(taskDir,[trial '.m'])), ...
            'A different %s is shadowing the master helper.',trial)
    end
    assert(strcmp(which(target),fullfile(stage,[target '.m'])) || ...
        (strcmp(name,'geopref') && strcmp(which(target),fullfile(root,'video','video_trial.m'))), ...
        'Resolved a different task source.')
    battery = ~isempty(pres);
    trialLog = {};
    if ~battery
        assert(isempty(Screen('Windows')) && PsychPortAudio('GetOpenDeviceCount')==0, ...
            'A previous session left an open window or stream.')
        pres = teMasterTimingProbe;
        cleanup = onCleanup(@() closeSession(pres));
        configurePresenter(pres,run,screen,strict)
    end
    pres.SkipAllFixations = ~strcmp(name,'breakimg');
    if strcmp(name,'oddball')
        pres.Paths('oddball_stim') = fullfile(source,'stimuli');
        choices = oddball_listVideoChoices(pres);
        assert(~isempty(choices))
        save(fullfile(run,'choices.mat'),'choices')
        return
    end
    legacyCleanup = master_legacy_inputs(stage,name,pres); %#ok<NASGU> keep until the trial ends
    pres.Tasks(name) = teTask(stage);
    if ~battery
        openDisplay(pres)
    end
    pres.TaskName = name;
    pres.GapPlayback = zeros(0,2);
    pres.WaitForAudio = ismember(name,{'aud_ss','audgate','ph2_mmn','oddball_pond'});
    list = teList;
    row = list.Table;
    row.Task = {name};
    row.Target = {target};
    row = master_timing_inputs(pres,root,stage,name,row,block);
    list.Table = row;
    pres.Lists(listName) = list;
    events = pres.Events;
    save(fullfile(run,'input.mat'),'row','events')
    first = numel(pres.Log) + 1;
    pres.StartTiming(hz,fullfile(run,'timing.mat'),displayID)
    if ~battery
        pres.StartSession()
    end
    rng(2020,'twister')
    pres.Deadline = GetSecs + 45;
    if ~isempty(block), pres.Deadline = GetSecs + 125; end
    if strcmp(name,'consat'), pres.Deadline = GetSecs + 90; end
    if ismember(name,{'resting_sleep','tactgate','resting_pond'})
        pres.Keys('Tab',[.50 2.5 3.1 3.8 4.5],'default')
    end
    pres.ExecuteList(listName)
    pres.Deadline = inf;
    tabPolls = pres.Tabs;
    if battery
        if isempty(pres.PresentationClock)
            error('TE:BatteryInterrupted','Session ended during the list.')
        end
        pres.StopTiming()
        logRange = [first numel(pres.Log)];
        trialLog = pres.Log(first:logRange(2));
        gapPlayback = pres.GapPlayback;
        save(fullfile(run,'operator.mat'),'tabPolls','logRange','gapPlayback')
    else
        % The isolated tracker is already final. Review its saved rows.
        pres.EndSession()
        save(fullfile(run,'operator.mat'),'tabPolls')
    end
end

function finishBlock(pres,defaults)
% A failed task may have left media running. Release only its resources.
% Keep the drawing layers, window pair and session open.
    % ExecuteList normally flushes the relay. Exceptions can bypass it.
    % Drain failed-trial markers before the next block records its start.
    for relay = 1:pres.EventRelays.Count
        pres.EventRelays.Items{relay}.Flush()
    end
    pres.Deadline = inf;
    pres.Animating = false;
    pres.CurrentVariables = struct;
    pres.ClearDrawBuffer()
    pres.EyeTracker.AOIs.Clear();
    pres.StopKeyboardReplay()
    pres.SwitchKeyboard('default')
    pres.KeyFlush()
    pres.Tabs = 0;
    pres.SpeechPrompt = false;
    pres.SpeechTabTime = nan;
    pres.TactileTabTime = nan;
    pres.TaskName = '';
    pres.WaitForAudio = false;
    if pres.AudioReady && PsychPortAudio('GetOpenDeviceCount')==1
        PsychPortAudio('Close',0)
    end
    pres.AudioReady = false;
    assert(PsychPortAudio('GetOpenDeviceCount')==0,'An audio stream remains open.')

    % TE closes movies at list end but keeps image textures for reuse.
    % These lists have independent stimulus keys, even on repeated tasks.
    % The same collection also holds TE's gaze and calibration textures.
    % These belong to the window and must survive the whole battery.
    % Fixation sounds are shared too. A completed file may still be
    % marked playing. Stop it explicitly before the next task or shutdown.
    for k = 1:numel(defaults.stimKeys)
        internal = pres.Stim(defaults.stimKeys{k});
        if internal.isSound && internal.Playing
            pres.StopStim(internal)
        end
    end

    blockKeys = setdiff(pres.Stim.Keys,defaults.stimKeys,'stable');
    for k = 1:numel(blockKeys)
        stim = pres.Stim(blockKeys{k});
        if stim.isImage
            handles = [stim.TexturePtr stim.PreviewTexturePtr];
            textures = intersect(handles,Screen('Windows'));
            if ~isempty(textures), Screen('Close',textures), end
            if stim.Prepared, stim.SetClosed(), end
        elseif stim.Prepared || stim.Playing
            pres.CloseStim(stim)
        end
        pres.Stim.RemoveItem(blockKeys{k})
    end
    pres.EventRelays.RemoveItemIfPresent('eeg')
    pres.BackColour = defaults.background;
    pres.LightPatchAutoOff = defaults.patchDuration;
end

function closeSession(pres)
% Older auditory code can leave its one stream open after an exception.
% The runner requires zero devices on entry and attenuates handle zero.
    ownsAudio = pres.AudioReady;
    pres.Shutdown()
    if ownsAudio && PsychPortAudio('GetOpenDeviceCount')==1
        PsychPortAudio('Close',0);
    end
end

function restoreState(previousPath,previousRng)
    path(previousPath)
    rng(previousRng)
end
