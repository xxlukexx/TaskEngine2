function compare_resource_sessions(before, after)
% Compare two saved manual_resource_session runs on the same laptop.
% Wall clocks, session paths and measured frame durations vary between runs.

    a = load(fullfile(before, 'measurements.mat'));
    b = load(fullfile(after, 'measurements.mat'));
    original = load(a.trackerFile, 'tracker');
    current = load(b.trackerFile, 'tracker');
    x = original.tracker;
    y = current.tracker;
    assert(isa(x, 'teTracker') && isa(y, 'teTracker'))
    assert(isequal(x.Fixture, y.Fixture))
    assert(isequal(x.Lists.Keys, y.Lists.Keys))
    assert(isequaln(x.Lists('fixture').Table, y.Lists('fixture').Table))
    assert(isequal(x.RegisteredEvents.Keys, y.RegisteredEvents.Keys))
    assert(isequaln(x.RegisteredEvents.Items, y.RegisteredEvents.Items))

    % Match every row and field in order, including the six known event times.
    assert(isequal(size(x.Log), size(y.Log)))
    times = {'date', 'timestamp', 'getsecstime', 'posixtime'};
    for k = 1:numel(x.Log)
        left = x.Log{k};
        right = y.Log{k};
        fields = fieldnames(left);
        assert(isequal(fields, fieldnames(right)))
        for f = 1:numel(fields)
            name = fields{f};
            u = left.(name);
            v = right.(name);
            fixedEvent = strcmp(left.topic, 'event') && ~strcmp(left.data, 'SYNC');
            if ismember(name, times) && ~(fixedEvent && strcmp(name, 'timestamp'))
                assert(isa(v, class(u)) && isequal(size(u), size(v)))
                assert(isfinite(u) && isfinite(v))
            elseif strcmp(name, 'kb_idx')
                % macOS may renumber the same internal keyboard between runs.
                originalKeyboard = u;
                currentKeyboard = v;
            elseif strcmp(name, 'activekb_idx')
                assert(isequal(u, originalKeyboard) && isequal(v, currentKeyboard))
            else
                assert(isequaln(u, v), 'Log row %d differs in %s.', k, name)
            end
        end
    end
    fprintf('CHECK matched %d log rows, lists and event registry\n', numel(x.Log))

    assert(isequal(size(a.frames), [60 40]) && isequal(size(b.frames), [60 40]))
    assert(isequal(a.frames.Properties.VariableNames, b.frames.Properties.VariableNames))
    states = {'FirstInBlock', 'PreviewSyncLevel', 'BufferedStimuli', 'LightPatchWhite'};
    assert(isequaln(a.frames(:, states), b.frames(:, states)))
    assert(all(diff(a.frames.EntrySecs) > 0) && all(diff(b.frames.EntrySecs) > 0))
    disp('CHECK matched 60 frames, 40 columns and four frame-state fields')
end
