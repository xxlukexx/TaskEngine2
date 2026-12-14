function results = manual_task_boundaries(root, folder, checkResults)
% Check task changes and movie lifetimes in a synthetic internal-panel session.
% Use a staged GEN2020 task root. Disable assertions only to record a baseline.
    if nargin < 3, checkResults = true; end
    assert(isempty(Screen('Windows')) && isequal(Screen('Screens'), 0))
    assert(~isfolder(folder))
    mkdir(folder)
    originalPath = path;
    restore = onCleanup(@() path(originalPath));
    fprintf('Presenter %s\n', which('tePresenter'))
    pres = teTaskBoundaryProbe;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.StampVideoOnSessionStart = false;
    pres.HandleTrialErrors = false;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.SetMonitorDiagonal(24, 16, 9, 'inches')
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_task_boundaries';
    pres.Tasks('a') = teTask(fullfile(root, 'tasks', 'emotion'));
    pres.Tasks('b') = teTask(fullfile(root, 'tasks', 'gap'));
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.ETPosthocCalibrationEnabled = true;
    pres.ETPosthocCalibrationFrequencySecs = 0;

    % Lowercase letters run. Uppercase letters mark disabled list items.
    % The last columns specify the subrange and expected executed sequence.
    cases = {
        'single',     'a',    1, 1, 'a'
        'same',       'aaa',  1, 3, 'aaa'
        'finalpair',  'abb',  1, 3, 'abb'
        'lastswitch', 'aab',  1, 3, 'aab'
        'returning',  'aba',  1, 3, 'aba'
        'skipmiddle', 'aBa',  1, 3, 'aa'
        'skipchange', 'aAb',  1, 3, 'ab'
        'skiplast',   'aaB',  1, 3, 'aa'
        'alloff',     'AB',   1, 2, ''
        'slice',      'baab', 2, 2, 'aa'
        'repeat',     'ab',   1, 2, 'aab'
    };
    for k = 1:size(cases, 1)
        pattern = cases{k,2};
        list = teList;
        rows = repmat(list.Table, numel(pattern), 1);
        rows.Task = cellstr(lower(pattern(:)));
        rows.Target(:) = {'teBoundaryTrial'};
        rows.Enabled = isstrprop(pattern(:), 'lower');
        rows.Position = (1:numel(pattern))';
        list.Table = rows;
        pres.Lists(cases{k,1}) = list;
    end
    pres.OpenWindow
    media = fullfile(root, 'tasks', 'emotion', 'stimuli', 'EN');
    pres.LoadStim(fullfile(media, 'emo_hap_en.mp4'), 'a', 'a')
    pres.LoadStim(fullfile(media, 'emo_anx_en.mp4'), 'b', 'b')
    pres.StartSession()
    for k = 1:size(cases, 1)
        pres.RepeatOnce = strcmp(cases{k,1}, 'repeat');
        pres.ExecuteList(cases{k,1}, cases{k,3}, cases{k,4})
        assert(~pres.Stim('a').isPrepared && ~pres.Stim('b').isPrepared)
    end
    pres.EndSession()

    % Inspect the rows actually written to disk, including the final offset.
    file = dir(fullfile(folder, '**', 'tracker_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder, file.name), 'tracker');
    log = saved.tracker.Log;
    results = cell(size(cases,1), 1);
    trialCounts = struct('a', 0, 'b', 0);
    for k = 1:size(cases,1)
        name = cases{k,1};
        inList = cellfun(@(r) strcmp(r.topic, 'list_management') && strcmp(r.source, name), log);
        start = find(inList & cellfun(@(r) isfield(r,'data') && isequal(r.data,'list_onset'), log));
        finish = find(inList & cellfun(@(r) isfield(r,'data') && isequal(r.data,'list_offset'), log));
        assert(isscalar(start) && isscalar(finish) && start < finish)
        part = log(start+1:finish-1);
        topics = string(cellfun(@(r) r.topic, part, 'UniformOutput', false));
        trials = part(topics == "trial_log_data");
        changes = part(topics == "task_change");
        stimuli = part(topics == "stim");
        observed = [trials{:}];
        if isempty(trials)
            actual = '';
            flags = false(1,0);
        else
            actual = [observed.task];
            flags = [observed.changing];
        end
        expected = cases{k,5};
        ends = false(size(expected));
        if ~isempty(expected)
            ends = [diff(double(expected)) ~= 0, true];
        end
        blocks = expected(ends);
        % A task can request a repeat only after it receives its prediction.
        predicted = ends;
        if strcmp(name, 'repeat'), predicted(1) = true; end
        opened = nnz(cellfun(@(r) startsWith(r.data, 'Prepared '), stimuli));
        closed = nnz(cellfun(@(r) startsWith(r.data, 'Closed '), stimuli));
        calibrations = nnz(topics == "test_calibration");
        fprintf('CASE %s rows=%s flags=%s opens=%d closes=%d markers=%d calibrations=%d\n', ...
            name, actual, mat2str(flags), opened, closed, numel(changes), calibrations)
        results{k} = struct('name', name, 'trials', actual, 'flags', flags, ...
            'opened', opened, 'closed', closed, 'markers', numel(changes), ...
            'calibrations', calibrations);
        if ~checkResults, continue, end
        assert(strcmp(actual, expected) && isequal(flags(:), predicted(:)), name)
        % Skips preserve the original list positions. A repeat has a new
        % trial number while retaining the original position.
        positions = cases{k,3} + (0:cases{k,4}-1);
        pattern = cases{k,2};
        positions = positions(isstrprop(pattern(positions), 'lower'));
        if strcmp(name, 'repeat'), positions = [1, 1, 2]; end
        for j = 1:numel(trials)
            task = expected(j);
            trialCounts.(task) = trialCounts.(task) + 1;
            assert(trials{j}.position == positions(j), name)
            assert(trials{j}.number == trialCounts.(task), name)
        end
        assert(opened == numel(blocks) && closed == numel(blocks), name)
        assert(numel(changes) == 2*numel(blocks), name)
        for j = 1:numel(blocks)
            first = changes{2*j-1};
            last = changes{2*j};
            assert(strcmp(first.data, 'task_onset') && strcmp(last.data, 'task_offset'), name)
            assert(strcmp(first.source, blocks(j)) && strcmp(last.source, blocks(j)), name)
        end
        assert(calibrations == max(0, numel(blocks)-1), name)
    end
    save(fullfile(folder, 'comparison.mat'), 'results')
end
