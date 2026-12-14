function manual_interrupted_trials(root, folder, checkResults)
% Reopen synthetic trial logs and check what survives an interruption.
% Use a staged GEN2020 task root. Pass false to capture the old behaviour.
    if nargin < 3, checkResults = true; end
    assert(isempty(Screen('Windows')) && isequal(Screen('Screens'), 0))
    assert(~isfolder(folder))
    mkdir(folder)
    originalPath = path;
    restore = onCleanup(@() path(originalPath));
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.StampVideoOnSessionStart = false;
    pres.HandleTrialErrors = true;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.SetMonitorDiagonal(24, 16, 9, 'inches')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_interruptions';
    pres.Tasks('probe') = teTask(fullfile(root, 'tasks', 'emotion'));
    pres.EventRelays('log') = teEventRelay_Log(pres);
    keys = {'plain', 'wrapped', 'empty', 'scalar', 'success'};
    if checkResults
        keys = [keys, {'wrappedSuccess', 'legacyError', 'legacySuccess'}];
    end
    pres.Lists('ordinary') = trialList(keys);
    pres.Lists('fatal') = trialList({'fatal', 'unreachable'});
    pres.OpenWindow
    pres.StartSession()
    pres.ExecuteList('ordinary')
    assert(isempty(fieldnames(pres.CurrentVariables)))

    % A failed EEG write must still stop execution. Read the fast save
    % before EndSession has a chance to flush any remaining results.
    stopped = false;
    try
        pres.ExecuteList('fatal')
    catch err
        if ~strcmp(err.identifier, 'tePresenter:EEGRelayFailure'), rethrow(err), end
        stopped = true;
    end
    assert(stopped)
    saved = load(pres.Tracker.Path_Tracker, 'tracker');
    fast = getArrayFromByteStream(saved.tracker);
    pres.EndSession()
    saved = load(pres.Tracker.Path_Tracker, 'tracker');
    checkLog(fast.Log, checkResults)
    checkLog(saved.tracker.Log, checkResults)
end

function list = trialList(keys)
% Keep the same task and trial entry point across all error cases.
    list = teList;
    rows = repmat(list.Table, numel(keys), 1);
    rows.Task(:) = {'probe'};
    rows.Target(:) = {'teInterruptedTrial'};
    rows.Key = keys(:);
    rows.Type(startsWith(keys, 'legacy')) = {'eck'};
    rows.Position = (1:numel(keys))';
    list.Table = rows;
end

function checkLog(log, checkResults)
% Compare each published sound with its saved record and original exception.
    trials = log(cellfun(@(r) strcmp(r.topic, 'trial_log_data'), log));
    errors = log(cellfun(@(r) strcmp(r.topic, 'trial_error'), log));
    events = log(cellfun(@(r) strcmp(r.topic, 'event') && isequal(r.data,'AFTER_SNAPSHOT'), log));
    keys = cellfun(@(r) r.key, trials, 'UniformOutput', false);
    fprintf('Rows %s. Errors %d. Events %d.\n', strjoin(keys, ' '), numel(errors), numel(events))
    if ~checkResults, return, end
    assert(isequal(keys(:)', {'plain','plain','wrapped','wrapped','scalar', ...
        'success','success','wrappedSuccess','wrappedSuccess', ...
        'legacyError','legacySuccess','fatal','fatal'}))
    assert(numel(errors) == 6 && numel(events) == 3)
    assert(numel(unique(cellfun(@(r) r.trialguid, errors, 'UniformOutput', false))) == 6)
    counts = [2 2 0 1 1 2];
    for k = 1:numel(errors)
        err = errors{k};
        assert(strcmp(err.source, 'teInterruptedTrial'))
        assert(endsWith(err.errorfile, 'teInterruptedTrial.m') && err.errorline > 0)
        if k == 6
            assert(strcmp(err.errorid, 'tePresenter:EEGRelayFailure'))
        else
            assert(strcmp(err.errorid, 'fixture:Interrupted'))
        end
        matching = trials(cellfun(@(r) strcmp(r.trialguid, err.trialguid), trials));
        assert(numel(matching) == counts(k))
        for j = 1:numel(matching)
            row = matching{j};
            assert(strcmp(row.erroridentifier, err.errorid))
            assert(strcmp(row.errormessage, err.errormessage))
            assert(strcmp(row.errorfile, err.errorfile) && row.errorline == err.errorline)
            if k == 6, assert(strcmp(row.status, 'interrupted_eeg_failure')), end
        end
    end
    assert(trials{5}.answer == 42)
    assert(trials{10}.answer == 7 && trials{11}.answer == 8)
    assert(~isfield(trials{11}, 'erroridentifier'))
    for k = [1 3 6 8 12]
        pair = [trials{k:k+1}];
        assert(isequal([pair.soundno], [1 2]) && isequal([pair.ev_sound], [100 102]))
        assert(isequaln([pair.actual_offset], [101 NaN]))
        assert(strcmp(pair(1).trialguid, pair(2).trialguid))
        assert(~isfield(pair, 'ev_after_snapshot'))
        if k < 12
            assert(all([pair.presenter_trialoffset] >= [pair.presenter_trialonset]))
            assert(isfield(pair, 'taskversion'))
        end
        if k == 6 || k == 8, assert(~isfield(pair, 'erroridentifier')), end
    end
end
