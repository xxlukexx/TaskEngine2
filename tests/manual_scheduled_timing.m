function manual_scheduled_timing(folder)
% Check call counts, patch state, injected delays and preview suppression
% on a single screen. This cannot verify actual exposure or display latency.

    assert(isequal(Screen('Screens'),0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.LightPatchEnabled = true;
    pres.LightPatchAutoOff = 0;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.OpenWindow()
    hz = Screen('NominalFrameRate',0);
    preflight = teCheckPresentation(pres,hz,fullfile(folder,'check.mat'),60);
    assert(preflight.targets == 60 && strcmp(preflight.status,'unqualified'))
    file = fullfile(folder,'timing.mat');
    pres.StartTiming(hz,file)
    pres.EventRelays('log') = teEventRelay_Log(pres);
    clock = pres.PresentationClock;

    % Record the initial blank and deliberately delay an isolated flip.
    pres.RefreshDisplay;
    WaitSecs(.08);
    [anchorTE,anchor] = pres.RefreshDisplay;
    clock.BeginSequence(anchor)
    pres.Animating = true;
    for k = 1:120
        if k == 12
            pres.LightPatchOn(2)
        elseif k == 40
            WaitSecs(5 / hz);
        elseif k == 60
            clock.ReserveSecs = inf;
        end
        pres.RefreshDisplay;
    end
    clock.EndSequence()
    pres.Animating = false;
    pres.SendEvent('DEFERRED_ANCHOR',anchorTE)
    WaitSecs(.08);
    pres.RefreshDisplay;
    pres.StopTiming()

    [summary,f,e,q] = teReviewTiming(file);
    assert(height(f)==123 && q.targets==120)
    assert(isequal(find(f.LightPatchWhite),[14;15]))
    assert(all(isnan(f.LateIntervals([1 2 end]))))
    assert(all(f.BudgetSkipped(62:122)) && all(isnan(f.PreviewSubmitSecs(62:122))))
    assert(e.Presentation(end)==2 && e.EventTE(end)==anchorTE)
    assert(f.SubmitMarginMs(42)<0 && f.LateIntervals(42)>0)
    assert(all(diff(f.TargetIndex(f.Scheduled))>=1))
    assert(strcmp(q.status,'unqualified'))
    assert(height(pres.TimingData)==120)
    disp(summary)
    disp(q)
    fprintf('Injected delay: %.2f ms past target at submission, %.2f ms VBL error\n', ...
        -f.SubmitMarginMs(42),f.ErrorMs(42))
end
