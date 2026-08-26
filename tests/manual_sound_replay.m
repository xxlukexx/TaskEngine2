function results = manual_sound_replay(action, soundFile, runFolder, scenario)
% MANUAL_SOUND_REPLAY Audible A/B test using the real Task Engine presenter.
% Run in a NEW MATLAB process. No engine methods or saved paths are changed.
% action: 'check' (no window/audio), 'play' (A/B), or 'regression'.
% regression checks default retriggers, stop/reopen and explicit resume on
% real PTB/GStreamer. It asserts both cached and backend playback positions.
% scenario: 'stop' (MS/NS-style), 'gap' (no explicit stop), or 'reopen'.
% Each condition uses a fresh teStim: three standard attempts, then three
% attempts differing only by CurrentTime=0 immediately before PlayStim.
% Windowed, sync tests skipped: this is NOT a latency validation.

    if nargin < 4, scenario = 'stop'; end
    action = validatestring(action, {'check', 'play', 'regression'});
    scenario = validatestring(scenario, {'stop', 'gap', 'reopen'});
    repo = fileparts(fileparts(mfilename('fullpath')));
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')), ...
        'The fresh clone must be first on the MATLAB path.');
    assert(exist(soundFile, 'file') == 2, 'Sound file not found.');
    assert(exist(runFolder, 'dir') == 7, 'Run folder must already exist.');
    info = audioinfo(soundFile);
    assert(info.Duration > 0 && info.Duration <= 10, ...
        'Use a sound lasting between zero and ten seconds.');
    required = {'Screen', 'PsychPortAudio', 'Assertlmtools', ...
        'lsl_loadlib', 'SplashScreen'};
    for i = 1:numel(required)
        found = which(required{i});
        fprintf('[AB] dependency %s = %s\n', required{i}, found);
        assert(~isempty(found), 'Missing dependency: %s', required{i});
    end
    fprintf('[AB] MATLAB=%s ARCH=%s\n', version, computer('arch'));
    fprintf('[AB] ENGINE=%s\n', which('tePresenter'));
    fprintf('[AB] SOUND=%s duration=%.6f rate=%d channels=%d\n', ...
        soundFile, info.Duration, info.SampleRate, info.NumChannels);
    fprintf('[AB] SCENARIO=%s\n', scenario);
    results = struct('action', action, 'scenario', scenario, 'soundFile', soundFile, ...
        'audioInfo', info, 'matlabVersion', version, ...
        'enginePath', which('tePresenter'), 'attempts', [], 'completed', false);
    if strcmp(action, 'check')
        issues = checkcode(mfilename('fullpath'), '-id');
        for i = 1:numel(issues)
            fprintf('[AB] CHECKCODE line=%d %s\n', issues(i).line, issues(i).message);
        end
        fprintf('[AB] CHECK_OK (no playback attempted)\n');
        return
    end

    % Preserve settings for interactive use too; the launcher uses a new process.
    oldVerbosity = Screen('Preference', 'Verbosity');
    oldSync = Screen('Preference', 'SkipSyncTests');
    fprintf('[AB] Constructing real tePresenter\n');
    try
        pres = tePresenter('adult');
    catch err
        cleanupScreens(oldSync, oldVerbosity);
        rethrow(err)
    end
    cleanupGuard = onCleanup(@() cleanupAll(pres, oldSync, oldVerbosity));
    pres.FullDebugOutput = false; % Avoid per-frame console output.
    Screen('Preference', 'Verbosity', 4); % Constructor defaults this to zero.
    pres.SkipSyncTests = true;
    % Use the public MonoScreenMode setter; the WindowMode setter depends
    % on an optional legacy AssertValueIsInList helper not present here.
    % Toggle before opening any window so its internal mode is set even
    % when the constructor already defaulted MonoScreenMode to true.
    pres.MonoScreenMode = false;
    pres.MonoScreenMode = true;
    pres.MonitorNumber = 0;
    pres.MonoScreenResolution = [900, 550];
    pres.SetMonitorDiagonal(14, 16, 10, 'inches'); % Only for readable test labels.
    pres.PreviewInWindow = true;
    pres.DrawTimingOnPreview = false;
    pres.DrawGazeOnPreview = false;
    pres.DrawAOIsOnPreview = false;
    pres.DrawEyeTrackerInfoOnPreview = false;
    pres.DisableKeyboardDuringSession = false;
    pres.StampVideoOnSessionStart = false;
    pres.SilentMode = false;
    pres.OpenWindow;
    Priority(0); % This is a listening test, not a timing benchmark.
    pres.KeyFlush;
    fprintf('[AB] WINDOW_READY; audio begins after the countdown\n');
    pump(8, 'Sound replay test - starting shortly', 'ESC or Q to abort');

    if strcmp(action, 'regression')
        runRegression;
        results.completed = true;
        saveResults(results, runFolder);
        fprintf('[AB] REGRESSION_COMPLETE; all playback-position assertions passed\n');
        pump(2, 'Sound regression checks passed', 'No task-side rewind calls were used');
        clear cleanupGuard
        return
    end

    modes = {'STANDARD', 'REWIND'};
    for modeIndex = 1:2
        % Separate objects/handles prevent A's state contaminating B.
        key = sprintf('audio_ab_%d', modeIndex);
        pres.LoadStim(soundFile, key);
        stim = pres.Stim(key);
        stim.Volume = 0.35; % Do not alter the Mac's system volume.
        pres.PrepareStim(stim);
        pump(4, [modes{modeIndex}, ' - three attempts'], ...
            'Listen for a complete sound on each numbered attempt');
        for attempt = 1:3
            entry = struct('mode', modes{modeIndex}, 'attempt', attempt, ...
                'cachedBefore', stim.CurrentTime, ...
                'backendBefore', Screen('GetMovieTimeIndex', stim.SoundPtr), ...
                'playingBefore', stim.Playing, 'handle', stim.SoundPtr);
            if modeIndex == 2
                stim.CurrentTime = 0; % The ONLY playback change in B.
            end
            entry.requestedPosition = stim.CurrentTime;
            label = sprintf('%s - attempt %d / 3', modes{modeIndex}, attempt);
            fprintf('[AB] TRIGGER %s cached=%.6f backend=%.6f requested=%.6f playing=%d\n', ...
                label, entry.cachedBefore, entry.backendBefore, ...
                entry.requestedPosition, entry.playingBefore);
            pres.PlayStim(stim);
            entry.backendAfterPlay = Screen('GetMovieTimeIndex', stim.SoundPtr);
            pump(info.Duration + 0.8, label, 'Sound may be silent: the number still advances');
            entry.cachedAfter = stim.CurrentTime;
            entry.backendAfter = Screen('GetMovieTimeIndex', stim.SoundPtr);
            entry.playingAfter = stim.Playing;
            if ~strcmp(scenario, 'gap')
                pres.StopStim(stim);
            end
            if strcmp(scenario, 'reopen') && attempt < 3
                pres.CloseStim(stim);
                pres.PrepareStim(stim);
            end
            results.attempts = [results.attempts; entry];
            save(fullfile(runFolder, 'results.mat'), 'results');
            fprintf('[AB] progress=%d/6 cachedAfter=%.6f backendAfter=%.6f playingAfter=%d\n', ...
                (modeIndex-1)*3+attempt, entry.cachedAfter, ...
                entry.backendAfter, entry.playingAfter);
            pump(1.5, label, 'Pause before the next attempt');
        end
        pres.CloseStim(stim);
    end
    results.completed = true;
    save(fullfile(runFolder, 'results.mat'), 'results');
    fid = fopen(fullfile(runFolder, 'results.json'), 'w', 'n', 'UTF-8');
    assert(fid ~= -1, 'Could not create results JSON.');
    fileGuard = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', jsonencode(results));
    clear fileGuard
    pump(3, 'Finished: STANDARD then REWIND', 'Please report which attempts you heard');
    fprintf('[AB] COMPLETE; audibility requires the listener report\n');
    clear cleanupGuard

    function pump(seconds, heading, detail)
        until = GetSecs + seconds;
        while GetSecs < until
            Screen('TextSize', pres.WindowPtr, 40);
            DrawFormattedText(pres.WindowPtr, ...
                sprintf('%s\n\n%s\n\nESC or Q to abort', heading, detail), ...
                'center', 'center', [255, 255, 255]);
            % Do not replace this with WaitSecs: it updates cached sound time.
            pres.RefreshDisplay;
            if pres.KeyPressed('ESCAPE') || pres.KeyPressed('q')
                error('manual_sound_replay:Aborted', 'Listener aborted the test.');
            end
        end
    end

    function runRegression
        key = 'sound_regression';
        pres.LoadStim(soundFile, key);
        stim = pres.Stim(key);
        stim.Volume = 0.35;
        pres.PrepareStim(stim);
        runCase('fresh sound', false, false);
        pump(info.Duration + .35, 'Regression: natural end', 'No StopStim call');
        assert(stim.CurrentTime >= info.Duration - .05, 'Sound did not reach EOF.');
        runCase('EOF without stop', false, false);
        pump(info.Duration + .35, 'Regression: stopped at end', '');
        pres.StopStim(stim);
        runCase('EOF then stop', false, false);
        pump(info.Duration * .4, 'Regression: retrigger during playback', '');
        runCase('already playing', false, false);
        pump(info.Duration * .4, 'Regression: stop partway', '');
        pres.StopStim(stim);
        runCase('stopped partway', false, false);
        pump(info.Duration * .4, 'Regression: close and prepare', '');
        pres.CloseStim(stim);
        pres.PrepareStim(stim);
        runCase('close and prepare', false, false);
        pump(info.Duration * .4, 'Regression: automatic prepare', '');
        pres.CloseStim(stim);
        runCase('close and automatic prepare', false, false);
        pump(info.Duration * .4, 'Regression: stimulus name lookup', '');
        pres.StopStim(stim);
        runCase('name lookup', false, true);
        pump(info.Duration * .4, 'Regression: explicit resume', '');
        pres.StopStim(stim);
        runCase('explicit resume', true, false);
        pump(.1, 'Regression: explicit seek', '');
        pres.StopStim(stim);
        stim.CurrentTime = info.Duration * .5;
        runCase('explicit seek', true, false);
        pump(info.Duration + .35, 'Regression: argument validation', '');
        try
            pres.PlayStim(stim, 1);
            error('manual_sound_replay:MissingValidation', 'Numeric restart flag was accepted.');
        catch err
            assert(strcmp(err.identifier, 'tePresenter:InvalidRestart'), ...
                'Unexpected restart-argument validation result: %s', err.message);
        end
        fprintf('[AB] INVALID_RESTART_REJECTED\n');
        pres.CloseStim(stim);

        function runCase(label, resume, byName)
            before = stim.CurrentTime;
            entry = struct('caseName', label, 'cachedBefore', before, ...
                'preparedBefore', stim.Prepared, 'resume', resume, ...
                'cachedAfterPlay', NaN, 'backendAfterPlay', NaN);
            if resume
                pres.PlayStim(stim, false);
            elseif byName
                pres.PlayStim(key);
            else
                pres.PlayStim(stim);
            end
            entry.cachedAfterPlay = stim.CurrentTime;
            entry.backendAfterPlay = Screen('GetMovieTimeIndex', stim.SoundPtr);
            results.attempts = [results.attempts; entry];
            saveResults(results, runFolder);
            if resume
                assert(before > .1 && before < info.Duration, 'Resume fixture is not partway through sound.');
                assert(stim.CurrentTime == before, 'Explicit resume lost the requested position.');
                assert(abs(entry.backendAfterPlay - before) < .2, 'Backend did not resume at the requested position.');
            else
                assert(stim.CurrentTime == 0, 'Default sound trigger did not reset cached position.');
                assert(entry.backendAfterPlay >= 0 && entry.backendAfterPlay < min(.2, info.Duration * .4), ...
                    'Backend did not restart near the beginning of the sound.');
            end
            fprintf('[AB] progress=%d/10 PASS %s cachedBefore=%.6f cachedAfterPlay=%.6f backend=%.6f\n', ...
                numel(results.attempts), label, before, stim.CurrentTime, entry.backendAfterPlay);
        end
    end

end

function saveResults(results, runFolder)
    save(fullfile(runFolder, 'results.mat'), 'results');
    fid = fopen(fullfile(runFolder, 'results.json'), 'w', 'n', 'UTF-8');
    assert(fid ~= -1, 'Could not create results JSON.');
    guard = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', jsonencode(results));
end

function cleanupAll(pres, oldSync, oldVerbosity)
    if ~isempty(pres) && isvalid(pres)
        try
            for i = 1:pres.Stim.Count
                stim = pres.Stim(i);
                if stim.isSound && stim.Prepared, pres.CloseStim(stim); end
            end
            pres.Shutdown;
        catch err
            fprintf('[AB] Cleanup warning: %s\n', err.message);
        end
    end
    cleanupScreens(oldSync, oldVerbosity);
end

function cleanupScreens(oldSync, oldVerbosity)
    Screen('CloseAll');
    Priority(0);
    % A failed startup may not have obtained keyboard permission. Cleanup
    % must not mask the original exception if PsychHID is unavailable.
    try
        ListenChar(0);
    catch err
        fprintf('[AB] Keyboard cleanup warning: %s\n', err.message);
    end
    ShowCursor;
    Screen('Preference', 'SkipSyncTests', oldSync);
    Screen('Preference', 'Verbosity', oldVerbosity);
end
