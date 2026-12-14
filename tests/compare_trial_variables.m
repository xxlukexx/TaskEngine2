function result = compare_trial_variables(beforeFolder, afterFolder)
% Compare two manual_trial_variables runs. Reopen the tracker files so
% assertions cover the logged rows, including final casing and GUIDs.

    before = readSessions(beforeFolder);
    after = readSessions(afterFolder);
    assert(isequal(before.eventOrder, after.eventOrder), 'Event order or ownership changed.')
    assert(numel(before.rows) == numel(after.rows))
    assert(~before.rows{1}.shared && after.rows{1}.shared)
    assert(~before.rows{1}.seesnested && after.rows{1}.seesnested)
    assert(after.rows{1}.nestedvalue == 43 && after.rows{1}.outervalue == 42)
    assert(after.rows{1}.ev_repeat == 101 && after.rows{1}.ev_nested == 100.5)
    assert(~isfield(after.rows{1}, 'ev_payload'))
    assert(after.rows{2}.ev_first_row == 103 && isnan(after.rows{3}.ev_first_row))
    assert(strcmp(after.rows{2}.answer, 'left') && strcmp(after.rows{3}.answer, 'right'))

    % Compare trial data separately from measurements that vary every run.
    measured = {'date','timestamp','trialguid','presenter_trialonset', ...
        'presenter_trialoffset','et_looking_time','et_looking_prop', ...
        'response_rt','srt','onset','offset','csgazeloc','csonloc', ...
        'gaponloc','psonloc','rewoffloc','rewonloc','troffloc','tronloc', ...
        'image_onset','image_offset','image_duration','movie_onset', ...
        'movie_offset','movie_duration'};
    n = numel(after.rows);
    target = strings(n, 1);
    added = cell(n, 1);
    changed = cell(n, 1);
    matched = zeros(n, 1);
    for k = 1:n
        old = before.rows{k};
        row = after.rows{k};
        target(k) = row.target;
        fields = fieldnames(row);
        original = fieldnames(old);
        assert(isequal(fields, lower(fields)))
        assert(~any(startsWith(original, 'ev_')))
        assert(all(ismember(original, fields)), 'Lost fields in %s.', row.target)
        marker = startsWith(fields, 'ev_');
        added{k} = setdiff(fields(~marker), original);
        changed{k} = {};
        for j = 1:numel(original)
            name = original{j};
            if strcmp(name, 'probe_image')
                assert(strcmp(row.probe_image.Name, old.probe_image.Name))
            elseif ~ismember(name, measured) && ~isequaln(old.(name), row.(name))
                changed{k}{end+1} = name;
            end
        end

        % A scalar field represents the last occurrence of a text event.
        % Cell payloads remain in the event stream. The second snapshot
        % explicitly stores NaN for a marker owned by the first snapshot.
        events = after.events{k};
        expected = struct;
        for j = 1:numel(events)
            event = events{j};
            if ischar(event.data)
                name = lower(matlab.lang.makeValidName(['ev_' event.data]));
                expected.(name) = event.timestamp;
            end
        end
        assert(isequal(sort(fieldnames(expected)), sort(fields(marker))))
        if k ~= 3
            assert(isequaln(orderfields(expected), orderfields(rmfield(row, fields(~marker)))))
            matched(k) = nnz(marker);
        end
        fprintf('%s  %d markers  added [%s]  changed [%s]\n', ...
            row.target, matched(k), strjoin(added{k}, ', '), strjoin(changed{k}, ', '))
    end

    % Changes in the two diagnostic flags and GAP task version are expected.
    assert(isempty(setdiff([changed{:}], {'shared','seesnested','taskversion'})))
    assert(isequal(added{1}, {'nestedvalue'}))
    inherited = {'fixation','image_duration','image_offset','image_onset', ...
        'quit','skipped','waitforkeypress'};
    assert(isequal(sort(added{4}(:)), sort(inherited(:))))
    assert(all(cellfun(@isempty, added([2 3 5:end]))))
    food = after.rows{4};
    assert(food.response_correct && food.response_made_left && ~food.response_made_right)
    assert(food.ev_gc_fixation_offset < food.ev_foodpref_probe_onset)
    assert(food.ev_foodpref_probe_onset < food.ev_foodpref_response_made)
    assert(after.rows{5}.valid && ~after.rows{6}.no_looks_to_any_item)
    assert(all(cellfun(@(r) r.skipped && ~r.quit, after.rows(7:9))))
    result = table(target, added, changed, matched);
    fprintf('Verified %d rows, %d event records and %d timestamps.\n', ...
        n, numel(after.eventOrder), sum(matched))
end

function run = readSessions(folder)
% Match events to their own session's trial IDs. IDs differ between runs.
    run.rows = {};
    run.events = {};
    run.eventOrder = strings(0, 1);
    for part = ["examples", "gen2020"]
        file = dir(fullfile(folder, part, '**', 'tracker_*.mat'));
        assert(isscalar(file), 'Expected one tracker file per example session.')
        saved = load(fullfile(file.folder, file.name), 'tracker');
        log = saved.tracker.Log;
        topics = cellfun(@(r) string(r.topic), log);
        assert(~any(topics == "trial_error"))
        rows = log(topics == "trial_log_data");
        ids = cellfun(@(r) string(r.trialguid), rows);
        if part == "examples"
            assert(numel(rows) == 4 && numel(unique(ids)) == 3 && ids(2) == ids(3))
        else
            assert(numel(rows) == 5 && numel(unique(ids)) == 5)
        end
        events = log(topics == "event");
        for j = 1:numel(events)
            event = events{j};
            label = event.data;
            if iscell(label)
                label = label{1};
            end
            if isempty(event.trialguid)
                assert(strcmp(label, 'SYNC'))
                owner = 0;
            else
                owner = find(ids == string(event.trialguid), 1);
                assert(~isempty(owner))
            end
            run.eventOrder(end+1,1) = part + "/" + owner + "/" + string(label);
        end
        for k = 1:numel(rows)
            run.rows{end+1} = rows{k};
            sameTrial = cellfun(@(e) strcmp(e.trialguid, rows{k}.trialguid), events);
            run.events{end+1} = events(sameTrial);
        end
    end
end
