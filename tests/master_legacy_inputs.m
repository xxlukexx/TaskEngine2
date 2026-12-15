function cleanup = master_legacy_inputs(stage,name,presenter)
% Isolate legacy input paths that bypass TE keyboard replay. Adapt only
% disposable staging copies and leave their source visible for inspection.

    [source,taskName] = fileparts(stage);
    [run,sourceName] = fileparts(source);
    [~,runName] = fileparts(run);
    assert(strcmp(name,taskName) && strcmp(name,runName) && strcmp(sourceName,'source'), ...
        'Legacy inputs may only be prepared in the runner staging directory.')
    cleanup = [];
    switch name
        case 'et_hab'
            % The observer reads KbQueueCheck directly. Keep its look
            % criterion intact and feed it one replayed press and release.
            observer = fileread(which('teLookingTimeKeyboard'));
            assert(count(observer,'KbQueueCheck(')==2)
            observer = strrep(observer,'teLookingTimeKeyboard','teMasterLookObserver');
            observer = strrep(observer,'KbQueueCheck(','master_look_queue(');
            writeCopy(fullfile(stage,'teMasterLookObserver.m'),observer)
            file = fullfile(stage,'et_hab_trial.m');
            trial = fileread(file);
            assert(count(trial,'teLookingTimeKeyboard(pres)')==1)
            trial = strrep(trial,'teLookingTimeKeyboard(pres)','teMasterLookObserver(pres)');
            writeCopy(file,trial)

        case 'consat'
            % Replace the raw blocking keyboard prompt in the test copy.
            % Run the practice and one repetition per contrast/background.
            file = fullfile(stage,'consat_doTrial.m');
            helper = fileread(file);
            assert(count(helper,'[~, pressed] = KbStrokeWait(kb_dev);')==1)
            assert(count(helper,'nrep = 10;')==1)
            helper = strrep(helper,'[~, pressed] = KbStrokeWait(kb_dev);', ...
                'WaitSecs(.25); pressed = zeros(1,256); pressed(KbName(''space'')) = 1;');
            helper = strrep(helper,'nrep = 10;','nrep = 1;');
            % The helper also declares pres global. Supply it once below.
            assert(count(helper,'function consat_doTrial(pres)')==1)
            helper = strrep(helper,'function consat_doTrial(pres)','function consat_doTrial(~)');
            writeCopy(file,helper)

            % This legacy script uses MATLAB globals, including the
            % presenter. Refuse to replace pre-existing experiment state.
            existing = whos('global');
            lines = regexp(helper,'(?m)^\s*global[ \t]+([^;\r\n%]+)','tokens');
            globals = regexp(strjoin([lines{:}]),'\w+','match');
            globals = unique(globals);
            ptbSetting = 'ptb_drawformattedtext_disableClipping';
            if ismember(ptbSetting,{existing.name})
                globals(strcmp(globals,ptbSetting)) = [];
            end
            assert(~any(ismember(globals,{existing.name})), ...
                'Existing global variables conflict with consat. Use a clean desktop.')
            cleanup = consatGlobals(globals,presenter);

        case 'tactgate'
            % Tactgate reads a tracker property. A registered participant
            % variable would also add the port to every subsequent task.
            port = addprop(presenter.Tracker,'TactorPort');
            port.Transient = true;
            cleanup = onCleanup(@() delete(port));
            presenter.Tracker.TactorPort = '-offlinemode';

        case 'singing'
            presenter.EventRelays('eeg') = teEventRelay_Log(presenter);
    end
    rehash
end

function writeCopy(file,code)
% Only the scratch source directory supplied by the runner is writable.
    fid = fopen(file,'w','n','UTF-8');
    assert(fid>=0)
    closeFile = onCleanup(@() fclose(fid));
    fprintf(fid,'%s',code);
end

function cleanup = consatGlobals(names,presenter)
% Supply and restore only the globals used by the legacy helper.
    global pres esc_key ptb_drawformattedtext_disableClipping
    previousClipping = ptb_drawformattedtext_disableClipping;
    initialPriority = Priority;
    cleanup = onCleanup(@() restoreGlobals(names,initialPriority,previousClipping));
    pres = presenter;
    esc_key = KbName('ESCAPE');
end

function restoreGlobals(names,initialPriority,previousClipping)
    global ptb_drawformattedtext_disableClipping
    ptb_drawformattedtext_disableClipping = previousClipping;
    Priority(initialPriority);
    clear('global',names{:})
end
