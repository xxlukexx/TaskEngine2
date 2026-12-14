function folder = manual_camera_timing(smokeTest)
% Film the same counter with blocking and immediate operator previews.
% Run manual_camera_timing from a fresh MATLAB desktop session. Pass true
% only for a short unattended check with example images for the decoder.

    if nargin == 0
        smokeTest = false;
    end
    repo = fileparts(fileparts(mfilename('fullpath')));
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')))
    assert(isempty(Screen('Windows')), 'Start in a fresh MATLAB session.')
    assert(isequal(Screen('Screens'), [0 1]), 'Wake both displays first.')

    setup.main = Screen('Resolution', 1);
    setup.preview = Screen('Resolution', 0);
    setup.hz = Screen('NominalFrameRate', 1);
    assert(setup.main.width == 3440 && setup.main.height == 1440, ...
        'Expected the external 3440 x 1440 display on PTB screen 1.')
    setup.matlab = version;
    setup.ptb = PsychtoolboxVersion;
    setup.seconds = 20;
    setup.smokeTest = smokeTest;
    setup.modes = {'blocking', 'immediate'};
    setup.skipSyncTests = true;
    if smokeTest
        setup.seconds = 2;
    end

    folder = fullfile(fileparts(repo), 'camera-runs', datestr(now,'yyyymmdd_HHMMSS'));
    assert(~isfolder(folder), 'Run folder already exists.')
    mkdir(folder)
    fprintf('Saving camera timing to %s\n', folder)

% Keep the main flip synchronised. This machine fails PTB calibration, so
% the independent check is the camera. Do not treat onsets as ground truth.

    sync = Screen('Preference', 'SkipSyncTests');
    debug = Screen('Preference', 'VisualDebugLevel');
    verbosity = Screen('Preference', 'Verbosity');
    priority = Priority;
    cleanup = onCleanup(@() finishCameraTest(sync, debug, verbosity, priority));

    pres = tePresenter;
    pres.FullDebugOutput = false;
    Screen('Preference', 'Verbosity', 3);
    pres.SkipSyncTests = setup.skipSyncTests;
    pres.MonitorNumber = 1;
    pres.SetMonitorDiagonal(34, 3440, 1440, 'inches');
    pres.PreviewInWindow = true;
    pres.DisableKeyboardDuringSession = false;
    pres.OpenWindow;
    setup.ifi = pres.TargetFrameTime;
    ptr = pres.WindowPtr;
    screen = Screen('Rect', ptr);
    Screen('TextSize', ptr, 52);

% Keep all bits on one scan line. The white frame is 36 by 6 units.
% Each of 16 adjacent pairs has a bright and dark half, keeping the total
% luminance constant. The outer pairs fix orientation. The first Gray bit
% identifies the block and the remaining bits identify the submitted frame.
% The final data pair alternates with frame parity to check the Gray word.

    unit = floor(.8 * screen(3) / 36);
    border = CenterRect([0 0 36*unit 6*unit], screen);
    inner = InsetRect(border, round(unit/2), round(unit/2));
    left = border(1) + (2:33) * unit;
    cells = [left; repmat(border(2) + unit, 1, 32); ...
        left + unit; repmat(border(4) - unit, 1, 32)];
    maxFrames = 4095;
    ids = uint16(0:8191);
    gray = bitxor(ids, bitshift(ids, -1));
    bits = false(16, numel(ids));
    bits([1 16], :) = true;
    for k = 1:13
        bits(k+1, :) = bitget(gray, 14-k);
    end
    bits(15, :) = bitget(ids, 1);
    bright = false(32, numel(ids));
    bright(1:2:end, :) = bits;
    bright(2:2:end, :) = ~bits;
    colours = repmat(20 + 210 * reshape(double(bright), 1, 32, []), 3, 1, 1);
    x = border(1) + mod((0:maxFrames) * 21, 35 * unit);
    marker = [x; repmat(border(4)+unit, 1, numel(x)); ...
        x + unit; repmat(border(4)+2*unit, 1, numel(x))];

% Leave a static target for focusing. Press Space after starting the camera.

    drawTarget(ptr, border, inner, cells, colours(:,:,1), marker(:,1))
    DrawFormattedText(ptr, 'Start recording    |    SPACE or click to begin    |    ESC to exit', ...
        'center', border(2)-160, 235);
    pres.RefreshDisplay;
    if ~smokeTest

        KbName('UnifyKeyNames');
        space = KbName('space');
        escape = KbName('ESCAPE');
        assert(~isempty(space) && ~isempty(escape))
        deadline = GetSecs + 900;
        released = false;
        KbCheck;
        GetMouse;
        fprintf('READY - press SPACE or click to start\n')
        while true

            [~, ~, keys] = KbCheck;
            [~, ~, buttons] = GetMouse;
            startPressed = any(keys(space)) || buttons(1);
            if any(keys(escape)) || GetSecs > deadline
                fprintf('Cancelled before recording\n')
                return
            end
            if released && startPressed
                break
            end
            released = ~startPressed;
            WaitSecs(.01);

        end
        fprintf('COUNTDOWN\n')
        for count = 3:-1:1

            drawTarget(ptr, border, inner, cells, colours(:,:,1), marker(:,1))
            DrawFormattedText(ptr, sprintf('Starting in %d', count), ...
                'center', border(2)-160, 235);
            pres.RefreshDisplay;
            WaitSecs(1);

        end

    end

% Warm up both paths before each measured block. No image readback, file
% access or video encoding takes place during the timed animation.

    blocks = cell(2, 1);
    for b = 1:2

        pres.PreviewFlipMode = setup.modes{b};
        offset = (b-1) * 4096;
        fprintf('Block %d/2  %s\n', b, setup.modes{b})
        if smokeTest
            for sample = [1 2 3 4 5 31 32 1000 2047 4095]
                drawTarget(ptr, border, inner, cells, colours(:,:,offset+sample+1), marker(:,sample))
                img = Screen('GetImage', ptr);
                imwrite(img, fullfile(folder, sprintf('code_%04d.png', offset+sample)))
            end
        end
        for w = 1:30
            drawTarget(ptr, border, inner, cells, colours(:,:,offset+1), marker(:,1))
            pres.RefreshDisplay;
        end
        pres.ClearTiming
        pres.Animating = true;
        start = GetSecs;
        f = 0;
        while GetSecs - start < setup.seconds

            f = f + 1;
            assert(f <= maxFrames, 'Frame counter exhausted. Check display sync.')
            drawTarget(ptr, border, inner, cells, colours(:,:,offset+f+1), marker(:,f))
            pres.RefreshDisplay;

        end
        pres.Animating = false;
        t = pres.TimingData;
        assert(height(t) == f)
        t.Frame = (1:f)';
        t.Code = offset + t.Frame;
        t.Condition = repmat(string(setup.modes{b}), f, 1);
        blocks{b} = t;
        Screen('FillRect', ptr, 48)
        if b == 1
            message = 'Keep recording    |    Second test next';
        else
            message = 'Done    |    Stop recording';
        end
        DrawFormattedText(ptr, message, 'center', 'center', 235);
        pres.RefreshDisplay;
        save(fullfile(folder, 'camera.mat'), 'setup', 'blocks')
        WaitSecs(2);

    end
    pres.CloseWindow
    clear cleanup
    frames = teFrameTiming(vertcat(blocks{:}), setup.hz);
    writetable(frames, fullfile(folder, 'frames.csv'))
    fprintf('Saved %d requests at nominal %g Hz\n', height(frames), setup.hz)

end

function drawTarget(ptr, border, inner, cells, colours, marker)
% Keep the surround dark so the decoder can locate the outer rectangle.

    Screen('FillRect', ptr, 48)
    Screen('FillRect', ptr, 240, border)
    Screen('FillRect', ptr, 12, inner)
    Screen('FillRect', ptr, colours, cells)
    Screen('FillRect', ptr, [80 195 225], marker)

end

function finishCameraTest(sync, debug, verbosity, priority)
% Restore the display even if the run is interrupted.

    Priority(priority);
    Screen('CloseAll');
    ShowCursor;
    Screen('Preference', 'SkipSyncTests', sync);
    Screen('Preference', 'VisualDebugLevel', debug);
    Screen('Preference', 'Verbosity', verbosity);

end
