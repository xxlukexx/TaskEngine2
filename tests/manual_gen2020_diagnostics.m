function manual_gen2020_diagnostics
% Exercise the lab display and logging changes on the internal Mac panel.
% Run startTaskEngineDev before this check. No eye tracker is required.

    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());

    % Empty trials have no rows. A batch of results must keep its values
    % and order even if the task subsequently reuses the handle.
    before = numel(pres.Log);
    row = struct('source', 'fixture', 'topic', 'trial_log_data', 'Result', 1);
    pres.AddLog(row([]))
    pres.AddLog(hstruct(row([])))
    assert(numel(pres.Log) == before)
    batch = repmat(row, 2, 2);
    for k = 1:4
        batch(k).Result = k;
    end
    extra = hstruct(row);
    extra.Result = 5;
    pres.AddLog(batch, extra)
    extra.Result = 99;
    rows = pres.Log(before + 1:end);
    assert(isequal(cellfun(@(r) r.result, rows(:))', 1:5))

    % A constructed exception has no stack. A thrown one should keep its
    % original source location. Neither requires a live trial.
    err = MException('fixture:Early', 'Missing stack');
    pres.WarnOfTrialError(err, struct([]))
    last = pres.Log{end};
    assert(strcmp(last.source, 'unknown_trial') && strcmp(last.errorid, err.identifier))
    assert(isempty(last.errorfile) && isnan(last.errorline))
    try
        error('fixture:Trial', 'Deliberate trial failure')
    catch trialError
        pres.WarnOfTrialError(trialError, hstruct('Target', 'fixture'))
        last = pres.Log{end};
        assert(strcmp(last.source, 'fixture') && strcmp(last.topic, 'trial_error'))
        assert(strcmp(last.errorfile, trialError.stack(1).file))
        assert(last.errorline == trialError.stack(1).line)
    end
    disp('CHECK result batches, empty results and trial errors')

    resolution = Screen('Resolution', 0);
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.OpenWindow

    % Mouse-style gaze lacks head coordinates. Draw one sample at a time
    % before testing a trail with missing eyes and an invalid face depth.
    pres.EyeTrackerPreviewGazeHistory = 0;
    samples = teConvertGaze([.25 .5; .6 .7; .1 .2; .5 .5; .4 .2], ...
        teGetSecs + (-4:0)' / 100, 'xyt', 'taskengine2');
    samples(2, 2) = NaN;
    samples(3, [4 19]) = [0 NaN];
    samples(4:5, [13:15 28:30]) = repmat([.4 .5 .5 .6 .5 .5], 2, 1);
    samples(4, [15 30]) = -.5;
    for k = 1:size(samples, 1)
        pres.EyeTracker.StoreNewGaze(samples(k, :));
        pres.DrawGaze
    end
    pres.EyeTrackerPreviewGazeHistory = 10;
    pres.DrawGaze
    pres.RefreshDisplay;
    assert(isequaln(samples, pres.EyeTracker.GetGaze))
    disp('CHECK single, missing, one-eye and mixed gaze plus unchanged buffer')

    sound = pres.Stim('snd_att_get_00001.wav');
    pres.PrepareStim(sound)
    quiet = evalc('pres.PlayStim(sound)');
    pres.StopStim(sound)
    pres.FullDebugOutput = true;
    verbose = evalc('pres.PlayStim(sound)');
    pres.FullDebugOutput = false;
    pres.StopStim(sound)
    assert(~contains(quiet, '[tePresenter.PlayStim]'))
    assert(contains(verbose, '[tePresenter.PlayStim]') && contains(verbose, sound.Filename))
    disp('CHECK silent playback with and without debug output')
end
