function metalAsyncTest(folder)
% Exercise one-frame overlap and the transitions that require a confirmed
% presentation. Run with no participant and no connected EEG relay.
    assert(isfolder(folder) && isempty(Screen('Windows')))
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SetMonitorDiagonal(34,3440,1440,'inches')
    pres.MonitorNumber = 1;
    pres.PreviewInWindow = true;
    pres.PreviewScale = .4;
    pres.PreviewMaxFPS = 30;
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.OpenWindow()
    pres.StartMetal(fullfile(folder,'metal'))
    assert(pres.MetalAsync)
    pres.EventRelays('log') = teEventRelay_Log(pres);
    file = fullfile(folder,'timing.mat');
    pres.StartTiming(100,file,2)
    pres.Animating = true;
    taskTimes = nan(100,1);
    for k = 1:numel(taskTimes)
        taskTimes(k) = pres.RefreshDisplay();
    end

    % A buffered event uses the very next drawable. A legacy call that
    % supplies its numeric onset must also wait before an external write.
    pres.SendEvent('boundary','on_next_refresh');
    boundary = pres.RefreshDisplay();
    pres.EventRelays('echo') = teEventRelay_Echo('fast');
    numeric = pres.RefreshDisplay();
    pres.SendEvent('numeric',numeric,'echo');
    pres.Events('test') = struct('task','probe','echo',44);
    registered = pres.RefreshDisplay();
    pres.SendRegisteredEvent('test',registered);

    % A caller may request confirmation for one draw or the whole session.
    pres.RefreshDisplay()
    forced = pres.RefreshDisplay('confirmed');
    pres.RefreshDisplay()
    pres.MetalAsync = false;
    sync = pres.RefreshDisplay();
    pres.MetalAsync = true;
    pres.RefreshDisplay()
    pres.Animating = false;
    pres.StopTiming()

    % The last call must be resolved without an extra refresh.
    [~,frames,events] = teReviewTiming(file);
    legacy = pres.TimingData;
    assert(height(frames)==108 && isequal(legacy.VBLSecs,frames.VBLSecs))
    assert(isequal(legacy.StimSecs,frames.StimSecs))
    assert(all(abs(legacy.FrameTime(2:end)-1000*diff(legacy.VBLSecs))<1e-6))
    assert(all(isfinite(frames.VBLSecs)) && all(diff(frames.VBLSecs)>0))
    assert(isequal(frames.ReturnedTE(1:100),taskTimes))
    assert(any(isfinite(frames.PredictionSecs(1:100))))
    assert(isequal(frames.FlipTE([101 105 107]),[boundary;forced;sync]))
    assert(all(isnan(frames.PredictionSecs([101 105 107]))))
    assert(isequal(unique(events.Presentation),[101;102;103]))
    assert(all(events.DispatchSecs>=frames.VBLSecs(events.Presentation)))
    disp(frames(100:end,{'MetalFrameID','PredictionErrorMs','MainWaitMs'}))
end
