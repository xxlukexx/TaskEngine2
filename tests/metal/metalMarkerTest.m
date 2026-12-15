function metalMarkerTest(folder, port, protocol)
% Exercise buffered PTB, synchronous Metal, then queued serial markers.
% Use a newly created Mac pseudoterminal only. Verify bytes at its master.
    assert(startsWith(port,'/dev/ttys') && isempty(Screen('Windows')))
    pres = teMarkerProbe;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SetMonitorDiagonal(34,3440,1440,'inches')
    pres.MonitorNumber = 1;
    pres.PreviewInWindow = true;
    pres.PreviewScale = .4;
    pres.PreviewFlipMode = 'immediate';
    pres.PreviewMaxFPS = 30;
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.OpenWindow()
    pres.EventRelays('log') = teEventRelay_Log(pres);
    pres.Events('TEST') = struct('task','probe','eeg',42);

    % A cancelled marker must never leak onto a later flip.
    pres.SendEvent('cancelled','on_next_refresh')
    pres.CancelFrameEvents()
    assert(isnan(pres.SendEvent('PTB','on_next_refresh')))
    ptb = pres.RefreshDisplay();
    pres.RefreshDisplay();
    pres.EventRelays('log').Flush()
    log = pres.Log;
    markers = log(cellfun(@(e) strcmp(e.topic,'event'),log));
    assert(isscalar(markers) && strcmp(markers{1}.data,'PTB') && markers{1}.timestamp==ptb)

    pres.StartMetal(fullfile(folder,'native'))
    pres.EventRelays('eeg') = teEventRelay_MetalSerial(port,protocol);
    file = fullfile(folder,'timing.mat');
    pres.StartTiming(100,file,2)
    pres.SendEvent(9,'on_next_refresh','eeg');
    pres.CancelFrameEvents()
    pres.SendEvent(10,'on_next_refresh','eeg');
    pres.SendRegisteredEvent('TEST','on_next_refresh');
    flip = pres.RefreshDisplay();
    pres.RefreshDisplay();
    pres.SendEvent(11,[],'eeg');

    % Four composites and three epochs. The first two groups should be
    % written on confirmation even while MATLAB is deliberately stalled.
    for k = 1:4
        assert(pres.CaptureFrame(false)==k)
    end
    sequence = teSequence(repelem(1:4,5),'ordered',[1 6 11 16]);
    pres.SendEvent(12,'on_next_refresh','eeg');
    sequence.SendRegisteredEvent(1,'TEST')
    sequence.SendEvent(6,13,'eeg')
    sequence.SendEvent(11,14,'eeg')
    sequence.SendEvent(16,15,'eeg')
    pres.Stall = true;
    [onset,offset,times,slots] = pres.PlaySequence(sequence);
    assert(isequal(slots,(1:20)') && all(diff(times)>0))
    assert(onset==times(1) && offset==times(end))
    pres.RefreshDisplay();
    pres.StopTiming()

    % An ordinary vector needs no events, timing log or explicit epochs.
    pres.PreviewMaxFPS = inf;
    blank = pres.CaptureFrame();
    [start,finish,shown,order] = pres.PlaySequence([blank blank blank]);
    assert(isequal(order,(1:3)') && start==shown(1) && finish==shown(3))
    [~,frames,events] = teReviewTiming(file);
    writetable(events,fullfile(folder,'events.csv'))
    selected = string(events.Relay)=="eeg";
    writes = events(selected,:);
    scheduled = writes([1 2 4:8],:);
    assert(isequal(scheduled.EventTE,[flip;flip;times([1 1 6 11 16])]))
    assert(all(isfinite(scheduled.Presentation)))
    delay = 1000*(scheduled.DispatchSecs-frames.VBLSecs(scheduled.Presentation));
    assert(all(delay>=0) && scheduled.ReturnSecs(5)<pres.Resumed)
    fprintf('Confirmed marker write delays (ms) %s\n',mat2str(delay',4))
end
