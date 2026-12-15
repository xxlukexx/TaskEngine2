function result = teCheckMetal(pres, hz, file, count, displayID)
% Compare ordinary responses and a queued 10 Hz patch before collection.
% Use only the sensor square. Keep these events out of the study tracker.
    assert(hz==100 && isequal(displayID,2) && count>=10)
    assert(~pres.LightPatchStatus, 'Finish the previous light patch before preflight.')
    enabled = pres.LightPatchEnabled;
    restore = onCleanup(@() restorePatch(pres, enabled));
    pres.LightPatchEnabled = true;
    pres.StartTiming(hz,file,displayID)
    stop = onCleanup(@() pres.StopTiming());
    direct = zeros(count+1,1);
    for k = 1:count+1
        direct(k) = pres.RefreshDisplay;
    end

    pres.DrawBackColour
    blank = pres.CaptureFrame(false);
    white = pres.CaptureFrame(true);
    target = 10;
    duration = max(3,ceil(count/hz));
    [sequence,edges] = teFlickerSequence(blank,white,white,target,duration,hz,0);
    [~,~,times,slots] = pres.PlaySequence(sequence);
    clear stop
    [~,frames,~,result] = teReviewTiming(file);
    % Use the actual drawable times even when tasks received predictions.
    dt = diff(frames.VBLSecs(1:count+1));
    result.predicted = nnz(isfinite(frames.PredictionSecs));
    result.wrongRefresh = nnz(abs(frames.PredictionErrorMs)>500/hz);
    result.directHz = 1/median(dt);
    [result.directHalfRateRun,result.directSlowRun] = teHalfRateRun(dt,true(size(dt)),1/hz);
    result.queuedHz = 1/median(diff(times));
    result.queuedLong = nnz(diff(times)>1.5/hz);
    result.queuedHalfRateRun = teHalfRateRun(diff(times),true(numel(times)-1,1),1/hz);
    epoch = sequence.Epoch(min(slots,numel(sequence.Frames)));
    presented = epoch([true diff(epoch)~=0]);
    result.missingEdges = numel(setdiff(edges,presented));
    patch = frames.LightPatchWhite(count+2:end);
    ons = times(diff([0;patch])>0);
    result.flickerTargetHz = target;
    result.flickerHz = nan;
    result.flickerOnsets = numel(ons);
    if numel(ons)>1
        result.flickerHz = (numel(ons)-1)/(ons(end)-ons(1));
    end
    result.queueWarning = result.queuedHalfRateRun>=10 || ...
        result.missingEdges>0 || numel(ons)~=duration*target || ...
        ~isfinite(result.flickerHz) || abs(result.flickerHz/target-1)>.02 || ...
        abs(result.queuedHz/hz-1)>.05 || any(diff(times)<=0);
    if (result.queueWarning || result.directSlowRun>=10) && ~strcmp(result.status,'unqualified')
        result.status = 'review';
    end
    fprintf('Direct %.2f Hz, queue %.2f Hz, patch %.3f of %g Hz, %d missing edges. %s.\n', ...
        result.directHz,result.queuedHz,result.flickerHz,target,result.missingEdges,result.status)
end

function restorePatch(pres, enabled)
% Leave the task's patch setting unchanged on exit.
    pres.LightPatchEnabled = enabled;
end
