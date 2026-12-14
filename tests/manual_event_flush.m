function manual_event_flush(folder)
% Check each fast save on disk while the presenter still holds its log.
% Run startTaskEngineDev in a fresh MATLAB desktop first.

    assert(~isfolder(folder), 'Choose a new output folder.')
    mkdir(folder)
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic';
    assert(pres.Tracker.Valid)

    % An ordinary relay can precede the log relay in the battery.
    pres.EventRelays('other') = teEventRelay;
    relay = teEventRelay_Log(pres);
    pres.EventRelays('log') = relay;
    relay.SendEvent('ONSET', 101, 'fixture');
    pres.FlushBuffer
    first = readEvents(pres);
    assert(isscalar(first) && strcmp(first{1}.data, 'ONSET'))
    assert(first{1}.timestamp == 101 && strcmp(first{1}.task, 'fixture'))

    % Saving again without a new event must leave the original row intact.
    pres.FlushBuffer
    repeated = readEvents(pres);
    assert(isequaln(first, repeated))

    relay.SendEvent('OFFSET', 202, 'fixture');
    pres.FlushBuffer
    both = readEvents(pres);
    assert(numel(both) == 2 && isequaln(first{1}, both{1}))
    assert(strcmp(both{2}.data, 'OFFSET') && both{2}.timestamp == 202)
    disp('CHECK first, repeated and subsequent fast saves')
end

function events = readEvents(pres)
% Fast saves store a serialised tracker until EndSession writes the object.

    saved = load(pres.Tracker.Path_Tracker, 'tracker');
    assert(isa(saved.tracker, 'uint8'))
    tracker = getArrayFromByteStream(saved.tracker);
    isEvent = cellfun(@(row) strcmp(row.topic, 'event'), tracker.Log);
    events = tracker.Log(isEvent);
    fprintf('CHECK presenter %d rows, disk %d rows, %d saved events\n', ...
        numel(pres.Log), numel(tracker.Log), numel(events))
    assert(isequaln(tracker.Log, pres.Log), 'Saved log differs from presenter log.')
end
