function [frames, setup] = manual_frame_timing(folder, skipSyncTests, framesPerBlock)
% Compare preview flip strategies while keeping the main stimulus fixed.
% Run in a fresh desktop MATLAB session with the repo and tests on path.
% manual_frame_timing(tempname, false)
% Passing true permits diagnostic runs after a failed PTB sync test.
% The trace records composition calls, not video. Readback on every frame
% would add a graphics synchronisation point to the path being measured.

    if nargin < 3
        framesPerBlock = 240;
    end
    validateattributes(framesPerBlock, {'numeric'}, {'scalar','integer','positive'})
    if nargin < 2
        skipSyncTests = false;
    end
    assert(~isfolder(folder), 'Choose a new folder for each run.')
    mkdir(folder)
    repo = fileparts(fileparts(mfilename('fullpath')));
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')))
    assert(isempty(Screen('Windows')), 'Use a fresh MATLAB session.')

% The external monitor is screen 1 on this laptop. Keep the two displays
% separate and record the actual modes before opening a window.

    assert(isequal(Screen('Screens'), [0 1]), 'Expected two screens, 0 and 1.')
    setup.main = Screen('Resolution', 1);
    setup.preview = Screen('Resolution', 0);
    setup.hz = Screen('NominalFrameRate', 1);
    assert(setup.hz > 0, 'Main display has no nominal refresh rate.')
    setup.matlab = version;
    setup.ptb = PsychtoolboxVersion;
    setup.skipSyncTests = skipSyncTests;
    setup.warmup = 40;
    setup.frames = framesPerBlock;
    modes = {'blocking', 'queued', 'immediate', 'capped', 'mainOnly'};
    setup.conditions = [modes, fliplr(modes)];

    oldSync = Screen('Preference', 'SkipSyncTests');
    oldDebug = Screen('Preference', 'VisualDebugLevel');
    oldVerbosity = Screen('Preference', 'Verbosity');
    oldPriority = Priority;
    cleanup = onCleanup(@() finishTest(oldSync, oldDebug, oldVerbosity, oldPriority));

    pres = tePresenter;
    pres.FullDebugOutput = false;
    Screen('Preference', 'Verbosity', 3);
    pres.SkipSyncTests = skipSyncTests;
    pres.MonitorNumber = 1;
    pres.SetMonitorDiagonal(34, setup.main.width, setup.main.height, 'inches');
    pres.PreviewInWindow = true;
    pres.DisableKeyboardDuringSession = false;
    pres.OpenWindow;
    setup.defaultPreviewMode = pres.PreviewFlipMode;
    setup.defaultPreviewMaxFPS = pres.PreviewMaxFPS;
    setup.ifi = pres.TargetFrameTime;
    setup.previewIFI = Screen('GetFlipInterval', pres.PreviewWindowPtr);

% Repeat in reverse order to check for drift. Leave disk writes, summaries
% and table construction outside the animation. Retain all warm-up rows.

    n = setup.frames + setup.warmup;
    x = round(linspace(0, setup.main.width - 200, n));
    y = round(setup.main.height / 2) - 100;
    blocks = cell(numel(setup.conditions), 1);
    for b = 1:numel(blocks)

        condition = setup.conditions{b};
        fprintf('Block %d/%d  %s\n', b, numel(blocks), condition)
        pres.DrawTimingOnPreview = true;
        pres.PreviewMaxFPS = Inf;
        flags = {};
        switch condition
            case 'capped'
                pres.PreviewFlipMode = 'immediate';
                pres.PreviewMaxFPS = 30;
            case 'mainOnly'
                flags = {'noPreviewFlip'};
            otherwise
                pres.PreviewFlipMode = condition;
        end

        pres.ClearTiming
        pres.Animating = true;
        for f = 1:n

            rect = [x(f), y, x(f) + 200, y + 200];
            Screen('FillRect', pres.WindowPtr, 180, rect);
            pres.RefreshDisplay(flags{:});

        end
        pres.Animating = false;
        t = pres.TimingData;
        assert(height(t) == n && isnan(t.FrameTime(1)))
        assert(all(diff(t.StimSecs) > 0), 'Non-monotonic main flip times.')
        % A skipped preview has no flip call. A non-waiting request has
        % a call duration but no measured onset or completion wait.
        requested = isfinite(t.PreviewSubmitSecs);
        assert(isequal(requested, isfinite(t.PreviewSyncLevel)))
        assert(isequal(t.PreviewSyncLevel == 0, isfinite(t.PreviewWaitSecs)))
        assert(all(isnan(t.PreviewStimSecs(t.PreviewSyncLevel ~= 0))))
        switch condition
            case 'mainOnly'
                assert(~any(requested))
            case 'capped'
                assert(requested(1) && any(~requested))
                assert(all(diff(t.EntrySecs(requested)) >= 1 / pres.PreviewMaxFPS))
            otherwise
                assert(all(requested))
        end

        t.Block = repmat(b, n, 1);
        t.Condition = repmat(string(condition), n, 1);
        t.Frame = (1:n)';
        t.Warmup = t.Frame <= setup.warmup;
        blocks{b} = t;

    end
    pres.CloseWindow
    clear cleanup

% Save the original records before interpreting the relative timings.

    raw = vertcat(blocks{:});
    save(fullfile(folder, 'timing.mat'), 'raw', 'setup')
    frames = teFrameTiming(raw, setup.hz);
    writetable(frames, fullfile(folder, 'frames.csv'))
    for b = 1:numel(blocks)

        use = frames.Block == b & ~frames.Warmup;
        dt = frames.FrameTime(use);
        fprintf('%s   median %.2f ms   %.1f fps   %d/%d long intervals\n',...
            setup.conditions{b}, median(dt), 1000 / mean(dt),...
            nnz(frames.EstimatedSkipped(use) > 0), numel(dt))

    end
    summary_frame_timing(folder);

end

function finishTest(sync, debug, verbosity, priority)
% Restore the display even if opening the preview or drawing fails.

    Priority(priority);
    Screen('CloseAll');
    ShowCursor;
    Screen('Preference', 'SkipSyncTests', sync);
    Screen('Preference', 'VisualDebugLevel', debug);
    Screen('Preference', 'Verbosity', verbosity);

end
