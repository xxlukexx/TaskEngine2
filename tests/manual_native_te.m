function frames = manual_native_te(outputFolder)
% Check TE rendering on a 14.2-inch Mac with only the internal display active.
% Run startTaskEngineDev first. This checks software behaviour only. PTB can
% report sync failures for windowed displays even when all assertions pass.

    if nargin < 1
        outputFolder = tempname;
    end
    assert(~isfolder(outputFolder), 'Choose a new output folder.')
    repo = fileparts(fileparts(mfilename('fullpath')));
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')))
    assert(strcmp(computer, 'MACA64'))
    assert(isequal(Screen('Screens'), 0), 'Disconnect external displays first.')
    assert(isempty(Screen('Windows')), 'Use a fresh MATLAB desktop.')
    mkdir(outputFolder)
    fprintf('Saving the native TE test in %s\n', outputFolder)
    fprintf('MATLAB %s %s\n', version, computer)
    disp(which('tePresenter'))
    disp(which('Screen'))
    disp(which('lsl_loadlib_'))
    disp(Screen('Version'))

    % Use the same keyboard, stimulus preparation and preview as the presenter.
    % Request sync checks and retain the warnings in the MATLAB transcript.
    oldPriority = Priority;
    oldSync = Screen('Preference', 'SkipSyncTests');
    oldVerbosity = Screen('Preference', 'Verbosity');
    cleanup = onCleanup(@() restoreDisplay(oldPriority, oldSync, oldVerbosity));
    resolution = Screen('Resolution', 0);
    disp(resolution)
    pres = tePresenter;
    assert(pres.MonoScreenMode)
    pres.KeyUpdate
    fprintf('Keyboard count %d\n', pres.Keyboards.Count)
    assert(pres.Keyboards.Count > 0)
    pres.FullDebugOutput = false;
    Screen('Preference', 'Verbosity', 3);
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.DisableKeyboardDuringSession = false;
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.OpenWindow
    fprintf('Preview mode %s\n', pres.PreviewFlipMode)

    % TE writes a baked copy alongside the image. Keep it with the test data.
    imagePath = fullfile(outputFolder, 'hamster.jpg');
    copyfile(fullfile(repo, 'assets', 'hamster.jpg'), imagePath)
    pres.LoadStim(imagePath, 'nativeImage')
    pres.PrepareStim(pres.Stim('nativeImage'))

    % Move the image across the display, making one request per frame.
    nFrames = 120;
    flipTime = nan(1, nFrames);
    localTime = nan(1, nFrames);
    pres.ClearTiming
    pres.Animating = true;
    for f = 1:nFrames
        x = 2 + 8 * f / nFrames;
        pres.DrawStim('nativeImage', [x 3 x+6 9])
        [flipTime(f), localTime(f)] = pres.RefreshDisplay;
    end
    pres.Animating = false;
    frames = pres.TimingData;

    % Exercise Shutdown with real struct log entries and both windows open.
    % Check its work before the emergency cleanup can close any leaked windows.
    logEntries = pres.Log;
    assert(any(cellfun(@isstruct, logEntries)), 'Expected a struct log entry.')
    assert(~isempty(Screen('Windows')))
    pres.Shutdown
    assert(~isvalid(pres), 'Shutdown left the presenter alive.')
    assert(isempty(Screen('Windows')), 'Shutdown left PTB windows or textures open.')
    clear cleanup
    fprintf('Presenter shutdown passed.\n')

    % Preserve the observations before checking the frame counts and clocks.
    writetable(frames, fullfile(outputFolder, 'frames.csv'))
    save(fullfile(outputFolder, 'check.mat'), 'resolution', 'flipTime', 'localTime', 'frames')
    previewCount = nnz(isfinite(frames.PreviewSubmitSecs));
    fprintf('Logged %d frames and %d preview requests.\n', height(frames), previewCount)
    assert(height(frames) == nFrames && all(frames.BufferedStimuli == 1))
    assert(previewCount == nFrames && all(frames.PreviewSyncLevel == 2))
    assert(all(isfinite(flipTime)) && all(isfinite(localTime)))
    assert(all(diff(localTime) > 0) && all(diff(frames.EntrySecs) > 0))
    fprintf('Native TE rendering passed. Physical display timing remains unverified.\n')

end

function restoreDisplay(priority, sync, verbosity)
% Release the main display and textures even when a test fails.

    Priority(priority);
    Screen('CloseAll');
    ShowCursor;
    Screen('Preference', 'SkipSyncTests', sync);
    Screen('Preference', 'Verbosity', verbosity);

end
