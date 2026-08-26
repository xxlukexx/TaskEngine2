function results = manual_gap_replay(action, taskFolder, assetFolder, runFolder)
% Actual GAP trials: three standard, then three with a single rewind added.
% Diagnostic presenter adds logging/labels/abort only. Real mouse tracker,
% AOIs, animations, trial state machine and GStreamer playback are retained.
% 'regression' runs the original GAP trial in both groups to test the engine
% fix without task-side rewind calls, including after reopening sounds.
% Does not run the BIO_PRE battery/session/list machinery or test latency.
    action = validatestring(action, {'check', 'play', 'regression'});
    repo = fileparts(fileparts(mfilename('fullpath')));
    assert(strcmp(which('tePresenter'), fullfile(repo, 'tePresenter.m')));
    addpath(taskFolder, '-begin');
    assert(strcmp(which('gap_trial'), fullfile(taskFolder, 'gap_trial.m')));
    assert(strcmp(which('gap_trial_rewind_ab'), fullfile(taskFolder, 'gap_trial_rewind_ab.m')));
    original = fileread(fullfile(taskFolder, 'gap_trial.m'));
    rewind = fileread(fullfile(taskFolder, 'gap_trial_rewind_ab.m'));
    expected = strrep(original, 'function vars = gap_trial(varargin)', ...
        'function vars = gap_trial_rewind_ab(varargin)');
    expected = strrep(expected, 'pres.PlayStim(stim.snd);', ...
        'stim.snd.CurrentTime = 0; pres.PlayStim(stim.snd);');
    assert(strcmp(rewind, expected), 'Unexpected changes in rewind trial copy.');
    required = {'Screen', 'Assertlmtools', 'lsl_loadlib', 'SplashScreen', ...
        'structFieldsToLowercase', 'teEyeTracker_mouse'};
    for i = 1:numel(required)
        found = which(required{i});
        fprintf('[AB] dependency %s = %s\n', required{i}, found);
        assert(~isempty(found), 'Missing dependency: %s', required{i});
    end
    assets = [dir(fullfile(assetFolder, '*.png')); dir(fullfile(assetFolder, '*.wav'))];
    assert(numel(assets) >= 20, 'Incomplete GAP asset set.');
    results = struct('action', action, 'experiment', 'actual_gap_trials', 'enginePath', which('tePresenter'), ...
        'standardPath', which('gap_trial'), 'rewindPath', which('gap_trial_rewind_ab'), ...
        'input', 'teEyeTracker_mouse', 'matlabVersion', version, 'seed', 42, ...
        'trials', struct([]), 'triggers', struct([]), 'events', struct([]), ...
        'completed', false);
    fprintf('[AB] ENGINE=%s\n[AB] STANDARD=%s\n[AB] REWIND=%s\n', ...
        results.enginePath, results.standardPath, results.rewindPath);
    fprintf('[AB] VARIANT_VERIFIED: function rename and one CurrentTime=0 insertion only\n');
    if strcmp(action, 'check')
        checks = {mfilename('fullpath'), which('tePresenterGapAudioProbe')};
        for f = 1:numel(checks)
            issues = checkcode(checks{f}, '-id');
            for i = 1:numel(issues)
                fprintf('[AB] CHECKCODE %s line=%d %s\n', checks{f}, issues(i).line, issues(i).message);
            end
        end
        fprintf('[AB] CHECK_OK assets=%d (no window/audio attempted)\n', numel(assets));
        return
    end

    oldVerbosity = Screen('Preference', 'Verbosity');
    oldSync = Screen('Preference', 'SkipSyncTests');
    try
        pres = tePresenterGapAudioProbe;
    catch err
        cleanupScreens(oldSync, oldVerbosity);
        rethrow(err)
    end
    cleanupGuard = onCleanup(@() cleanupAll(pres, oldSync, oldVerbosity));
    pres.FullDebugOutput = false;
    Screen('Preference', 'Verbosity', 4);
    pres.SkipSyncTests = true;
    pres.MonoScreenMode = false;
    pres.MonoScreenMode = true;
    pres.MonitorNumber = 0;
    pres.MonoScreenResolution = [1000 625];
    pres.SetMonitorDiagonal(14, 16, 10, 'inches');
    pres.PreviewInWindow = true;
    pres.DrawTimingOnPreview = false;
    pres.DrawGazeOnPreview = false;
    pres.DrawAOIsOnPreview = false;
    pres.DrawEyeTrackerInfoOnPreview = false;
    pres.DrawGazeOffscreenMessage = false;
    pres.DisableKeyboardDuringSession = false;
    pres.StampVideoOnSessionStart = false;
    pres.SilentMode = false;
    pres.OpenWindow;
    Priority(0);
    pres.EyeTracker = teEyeTracker_mouse;
    pres.EventRelays('log') = teEventRelay_Log(pres);
    task = teTask(taskFolder, 'gap_trial');
    pres.Tasks('gap') = task;
    for i = 1:numel(assets)
        file = fullfile(assetFolder, assets(i).name);
        pres.LoadStim(file, assets(i).name, 'gap');
        stim = pres.Stim(assets(i).name);
        if stim.isSound, stim.Volume = 0.35; end
        pres.PrepareStim(stim);
    end
    fprintf('[AB] READY assets=%d mouseRate=%.3f\n', numel(assets), pres.EyeTracker.SampleRate);
    pres.ABLabel = 'GAP audio test: move pointer onto clock, then cloud. ESC/Q quits.';
    pump(pres, 2, 'Mouse tracker check');
    gaze = pres.EyeTracker.Buffer;
    assert(size(gaze, 1) > 5, 'Mouse tracker did not accumulate gaze samples.');
    fprintf('[AB] MOUSE_CHECK samples=%d columns=%d\n', size(gaze, 1), size(gaze, 2));
    save(fullfile(runFolder, 'mouse_preflight.mat'), 'gaze');
    clear gaze
    modes = {'STANDARD', 'REWIND'};
    functions = {@gap_trial, @gap_trial_rewind_ab};
    if strcmp(action, 'regression')
        % Both groups call the byte-for-byte original GAP trial. Repeating
        % after reopening sounds also checks a block boundary.
        modes = {'ENGINE FIX - BLOCK 1', 'ENGINE FIX - BLOCK 2'};
        functions = {@gap_trial, @gap_trial};
    end
    try
        for m = 1:2
            % B starts with fresh sound handles. No resets/stops occur between
            % trials within either group. A began with newly loaded sounds.
            if m == 2
                for i = 1:numel(assets)
                    stim = pres.Stim(assets(i).name);
                    if stim.isSound
                        pres.CloseStim(stim);
                        if ~strcmp(action, 'regression'), stim.CurrentTime = 0; end
                        pres.PrepareStim(stim);
                    end
                end
            end
            pres.ABMode = modes{m};
            pres.ABTrial = 0;
            pres.ABLabel = sprintf('%s: three GAP trials. ESC/Q quits.', modes{m});
            fprintf('[AB] WAITING_FOR_SPACE %s; pointer onto centre clock then right cloud\n', modes{m});
            pres.KeyFlush;
            pres.ABDeadline = GetSecs + 90;
            while ~pres.KeyPressed('space')
                drawMessage(pres, 'Press SPACE to start\n\nMove the pointer onto the central clock.\nWhen the cloud appears on the right, move onto it.\n\nListen for centre, cloud and reward sounds.');
                pres.RefreshDisplay;
            end
            pres.ABDeadline = inf;
            pump(pres, 3, 'Starting: position pointer in the centre');
            for t = 1:3
                pres.ABTrial = t;
                pres.ABLabel = sprintf('%s - GAP trial %d / 3. Pointer: clock then cloud. ESC/Q quits.', modes{m}, t);
                pump(pres, 2, 'Next trial: return pointer to the centre');
                rng(results.seed, 'twister'); % Same chosen CS/reward/image every trial.
                vars = struct('type', 'trial', 'side', '2', 'condition', 'GAP', ...
                    'audio_system', 'gstreamer');
                nSounds = numel(pres.ABTriggers);
                nEvents = numel(pres.ABEvents);
                nGaze = size(pres.EyeTracker.Buffer, 1);
                pres.ABDeadline = GetSecs + 25;
                fprintf('[AB] TRIAL_BEGIN %s %d\n', modes{m}, t);
                vars = functions{m}(pres, vars, task);
                pres.ABDeadline = inf;
                % Continue normal display updates so every sound can reach EOF.
                pump(pres, 2, 'Trial finished');
                trialEvents = pres.ABEvents(nEvents+1:end);
                trialSounds = pres.ABTriggers(nSounds+1:end);
                rewardReached = any(strcmp({trialEvents.event}, 'GAP_PS_GAZE'));
                entry = struct('mode', modes{m}, 'trial', t, 'vars', vars, ...
                    'soundCount', numel(trialSounds), 'rewardReached', rewardReached, ...
                    'gazeSamples', size(pres.EyeTracker.Buffer, 1) - nGaze);
                results.trials = [results.trials; entry];
                results = saveResults(results, pres, runFolder);
                fprintf('[AB] progress=%d/6 reward=%d sounds=%d gazeSamples=%d valid=%d\n', ...
                    (m-1)*3+t, rewardReached, entry.soundCount, entry.gazeSamples, vars.valid);
                assert(rewardReached && numel(trialSounds) == 3, ...
                    'Incomplete trial: gaze must reach both clock and cloud to compare all three sounds.');
            end
        end
        names = {pres.ABTriggers.sound};
        assert(numel(names) == 18 && isequal(names(1:9), names(10:18)), ...
            'A/B sound sequences did not match.');
        if strcmp(action, 'regression')
            assert(all([pres.ABTriggers.cachedAfterPlay] == 0), ...
                'The engine did not rewind an unchanged GAP trial trigger.');
            assert(all([pres.ABTriggers.backendAfterPlay] >= 0 & ...
                [pres.ABTriggers.backendAfterPlay] < .2), ...
                'A sound did not restart near the beginning.');
        else
            assert(all([pres.ABTriggers(10:18).requestedPosition] == 0), ...
                'A rewind trigger did not start at zero.');
        end
        results.completed = true;
        results = saveResults(results, pres, runFolder);
        gaze = pres.EyeTracker.Buffer;
        save(fullfile(runFolder, 'mouse_gaze.mat'), 'gaze');
        fprintf('[AB] COMPLETE six actual GAP trials, 18 sound triggers; audibility needs listener report\n');
        pres.ABLabel = 'Finished: both groups complete';
        pump(pres, 4, 'Please report the sounds you heard in each group');
    catch err
        results.error = getReport(err, 'extended', 'hyperlinks', 'off');
        saveResults(results, pres, runFolder);
        rethrow(err)
    end
    clear cleanupGuard
end

function results = saveResults(results, pres, runFolder)
    results.triggers = pres.ABTriggers;
    results.events = pres.ABEvents;
    save(fullfile(runFolder, 'results.mat'), 'results');
    fid = fopen(fullfile(runFolder, 'results.json'), 'w', 'n', 'UTF-8');
    assert(fid ~= -1, 'Could not create results JSON.');
    guard = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', jsonencode(results));
end

function pump(pres, seconds, message)
    until = GetSecs + seconds;
    while GetSecs < until
        drawMessage(pres, message);
        pres.RefreshDisplay;
    end
end

function drawMessage(pres, message)
    Screen('TextSize', pres.WindowPtr, 42);
    DrawFormattedText(pres.WindowPtr, message, 'center', 'center', [255 255 255]);
end

function cleanupAll(pres, oldSync, oldVerbosity)
    pres.ABDeadline = inf;
    try
        for i = 1:pres.Stim.Count
            stim = pres.Stim(i);
            if stim.isSound && stim.Prepared, pres.CloseStim(stim); end
        end
        pres.Shutdown;
    catch err
        fprintf('[AB] Cleanup warning: %s\n', err.message);
    end
    cleanupScreens(oldSync, oldVerbosity);
end

function cleanupScreens(oldSync, oldVerbosity)
    Screen('CloseAll');
    Priority(0);
    try
        ListenChar(0);
    catch err
        fprintf('[AB] Keyboard cleanup warning: %s\n', err.message);
    end
    ShowCursor;
    Screen('Preference', 'SkipSyncTests', oldSync);
    Screen('Preference', 'Verbosity', oldVerbosity);
end
