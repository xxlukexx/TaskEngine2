function manual_mouse_sampling
% Check mouse-derived gaze against the clock on the single-panel test Mac.
% Run startTaskEngineDev first. The test reads the cursor without moving it.

    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    resolution = Screen('Resolution', 0);
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.OpenWindow
    pres.EyeTracker = teEyeTracker_mouse;
    tracker = pres.EyeTracker;
    displayRate = tracker.SampleRate;
    tracker.SampleRate = single(60);

    % The first reading starts the clock and is available immediately.
    before = teGetSecs;
    first = tracker.UpdateGaze();
    after = teGetSecs;
    assert(isequal(size(first), [1 33]) && tracker.HasGaze)
    origin = first(1);
    assert(before <= origin && origin <= after)
    assert(isequaln(first, tracker.GetGaze()))

    % Repeat the original fast-poll test and include several missed intervals.
    % Bound each reading by actual call times so scheduler jitter is harmless.
    delays = [repmat(.004, 1, 30), .045, .039, .003, .009, .1, .006, .018];
    count = 1;
    emptyPolls = 0;
    for k = 1:numel(delays)
        WaitSecs(delays(k));
        before = teGetSecs;
        chunk = tracker.UpdateGaze();
        after = teGetSecs;
        n = size(chunk, 1);
        if isempty(chunk)
            emptyPolls = emptyPolls + 1;
        else
            assert(size(chunk, 2) == 33)
            expected = origin + (count:count+n-1)' / 60;
            assert(isequal(chunk(:, 1), expected))
            assert(chunk(end, 1) <= after)
            assert(isequaln(chunk(:, 2:3), repmat(chunk(1, 2:3), n, 1)))
        end
        count = count + n;
        assert(origin + count / 60 > before, 'Missed a sample due before this poll.')
        if k == 30
            fprintf('CHECK fast polling returned %d rows in %.3f s\n', count - 1, after - origin)
        elseif delays(k) >= .1
            assert(n >= 6, 'Expected at least six samples after a 100 ms gap.')
        end
    end
    assert(emptyPolls > 0, 'No early polls observed. Repeat with a less busy desktop.')
    gaze = tracker.GetGaze();
    assert(isequal(size(gaze), [count 33]))
    assert(isequal(gaze(:, 1), origin + (0:count-1)' / 60))
    assert(isequaln(gaze(:, 2:3), gaze(:, 17:18)))
    assert(isequal(gaze(:, 1), gaze(:, 32), gaze(:, 33)))
    fprintf('CHECK %d samples at 60 Hz with %d early polls\n', count, emptyPolls)

    % Return to the actual display rate. Check the normal presenter path,
    % including the initial gaze history delivered when an AOI is added.
    tracker.SampleRate = displayRate;
    area = teAOI([0 0 1 1]);
    tracker.AOIs('screen') = area;
    for frame = 1:12
        pres.RefreshDisplay;
    end
    updated = tracker.GetGaze();
    added = size(updated, 1) - count;
    assert(added > 0 && isequaln(gaze, updated(1:count, :)))
    assert(isequal(updated(count+1:end, 1), gaze(end, 1) + (1:added)' / displayRate))
    assert(all(diff(updated(:, 1)) > 0))
    assert(isequal(area.Buffer.Time, updated(:, 1)))
    fprintf('CHECK %d more samples at %.4f Hz, all AOI timestamps matched\n', added, displayRate)
end
