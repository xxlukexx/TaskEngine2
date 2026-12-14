function result = check_gen2020_et(folder)
% Check a synthetic GEN2020 ET run against the trial plan and saved gaze.
% Report discrepancies in the lab task fields without modifying the data.

    plan = load(fullfile(folder, 'plan.mat'), 'comp');
    trackerFile = dir(fullfile(folder, '**', 'tracker_*.mat'));
    gazeFile = dir(fullfile(folder, '**', 'eyetracking_*.mat'));
    assert(isscalar(trackerFile) && isscalar(gazeFile))
    saved = load(fullfile(trackerFile.folder, trackerFile.name), 'tracker');
    recorded = load(fullfile(gazeFile.folder, gazeFile.name), 'eyetracker');
    data = recorded.eyetracker;
    if isa(data, 'uint8')
        data = getArrayFromByteStream(data);
    end
    assert(strcmp(data.TrackerType, 'replay') && isfield(data.Notepad, 'FollowAOIs'))
    gaze = data.Buffer;
    assert(size(gaze, 2) == 33 && all(diff(gaze(:, 1)) > 0))
    assert(isequal(gaze(:, 1), gaze(:, 32), gaze(:, 33)))
    assert(isequaln(gaze(:, 2:4), gaze(:, 17:19)))
    result.samples = size(gaze, 1);
    result.rate = data.SampleRate;
    result.maxIntervalError = max(abs(diff(gaze(:, 1)) - 1/data.SampleRate));
    fprintf('Gaze %d samples at %g Hz, max clock error %.3f us per interval\n', ...
        result.samples, result.rate, result.maxIntervalError * 1e6)

    % Match task order and trial identities independently of the progress log.
    log = saved.tracker.Log;
    topics = string(cellfun(@(r) r.topic, log, 'UniformOutput', false));
    trials = log(topics == "trial_log_data");
    tasks = string(cellfun(@(r) r.task, trials, 'UniformOutput', false));
    ids = string(cellfun(@(r) r.trialguid, trials, 'UniformOutput', false));
    planned = string(cellfun(@(r) r.Task, plan.comp, 'UniformOutput', false));
    assert(isequal(tasks(:), planned(:)) && numel(unique(ids)) == numel(trials))
    result.count = numel(trials);
    result.skipped = nnz(cellfun(@(r) isfield(r, 'skipped') && r.skipped, trials));
    % Older runs do not have the test-only Tab markers. The lab video
    % trial can report skipped=false even after a confirmed Tab.
    tab = log(topics == "synthetic_tab");
    result.videoTabs = nnz(cellfun(@(r) strcmp(r.data, 'video_trial'), tab));
    if result.videoTabs > 0
        fprintf('Video Tab deliveries before the blanking flip: %d\n', result.videoTabs)
    end
    result.events = nnz(topics == "event");
    result.phc = nnz(topics == "phc_measurement");
    result.eventFields = nnz(cellfun(@(r) any(startsWith(fieldnames(r), 'ev_')), trials));
    fprintf('Matched %d planned trials, %d marked skipped, %d events, %d posthoc points, %d rows with ev_ fields\n', ...
        result.count, result.skipped, result.events, result.phc, result.eventFields)
    for task = unique(tasks(:))'
        fprintf('  %s %d\n', task, nnz(tasks == task))
    end

    % Compare the first actual lateral gaze to the side requested by GAP.
    % The task's own SRT ends at the reward command, after gaze is detected.
    gap = trials(tasks == "gap");
    firstShift = nan(numel(gap), 1);
    correctSide = false(numel(gap), 1);
    for k = 1:numel(gap)
        r = gap{k};
        interval = gaze(:, 1) >= r.psonloc & gaze(:, 1) <= r.rewonloc;
        sample = find(interval & abs(gaze(:, 2) - .5) > .15, 1);
        if ~isempty(sample)
            firstShift(k) = gaze(sample, 1) - r.psonloc;
            correctSide(k) = (gaze(sample, 2) < .5) == strcmp(r.side, '1');
        end
    end
    valid = cellfun(@(r) r.valid, gap);
    srt = cellfun(@(r) r.srt, gap);
    result.gap = table(firstShift, correctSide, valid(:), srt(:), ...
        'VariableNames', {'firstShift','correctSide','valid','srt'});
    fprintf('GAP %d/%d correct side, %d valid, median shift %.1f ms, median SRT %.1f ms\n', ...
        nnz(correctSide), numel(gap), nnz(valid), median(firstShift)*1000, median(srt)*1000)

    % Inspect the per-trial matrices rather than trusting summary flags.
    search = trials(tasks == "vissearch_ox");
    visits = zeros(numel(search), 1);
    firstMatches = false(numel(search), 1);
    flagMismatch = false(numel(search), 1);
    for k = 1:numel(search)
        r = search{k};
        file = dir(fullfile(trackerFile.folder, ['vissearch_ox_*_' r.trialguid '.mat']));
        assert(isscalar(file))
        raw = load(fullfile(file.folder, file.name), 'in', 'tab_aois');
        visits(k) = nnz(any(raw.in, 1));
        first = find(any(raw.in, 2), 1);
        flagMismatch(k) = r.no_looks_to_any_item ~= isempty(first);
        if isempty(first)
            firstMatches(k) = isnan(r.first_look_aoi_idx);
        else
            indices = find(raw.in(first, :));
            firstMatches(k) = isequal(indices(:), r.first_look_aoi_idx(:)) && ...
                strcmp(raw.tab_aois.label{indices(1)}, r.first_look_aoi_label);
        end
    end
    result.search = table(visits, firstMatches, flagMismatch);
    fprintf('Search %d/%d first looks matched, %d inconsistent no-look flags, visits %d to %d\n', ...
        nnz(firstMatches), numel(search), nnz(flagMismatch), min(visits), max(visits))
end
