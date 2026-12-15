function result = teCheckPresentation(pres, hz, file, count, displayID)
% Run an explicit static-screen preflight after OpenWindow, before starting
% data collection. Retain first-use costs. Never certify physical timing from
% software timestamps. A study can reject a run using the returned evidence.

    if nargin < 4, count = 300; end
    if nargin < 5, displayID = []; end
    validateattributes(count, {'double'}, {'scalar','integer','positive','finite'})
    assert(~pres.Animating && isempty(pres.PresentationClock), ...
        'Finish any active animation and timing recording first.')
    if pres.MetalActive
        result = teCheckMetal(pres,hz,file,count,displayID);
        return
    end
    pres.StartTiming(hz,file,displayID)
    cleanup = onCleanup(@() finishCheck(pres));

    [~, anchor] = pres.RefreshDisplay;
    pres.PresentationClock.BeginSequence(anchor)
    for k = 1:count
        pres.RefreshDisplay;
    end
    pres.PresentationClock.EndSequence()
    pres.StopTiming()
    [~,frames,~,result] = teReviewTiming(file);
    result.requested = count;
    result.ptbHz = count / (frames.VBLSecs(end) - anchor);
    intervals = diff(frames.VBLSecs);
    [result.directHalfRateRun,result.directSlowRun] = ...
        teHalfRateRun(intervals,true(size(intervals)),1/hz);
    if result.directSlowRun>=10 && ~strcmp(result.status,'unqualified')
        result.status = 'review';
    end
    result.previewRequests = nnz(isfinite(frames.PreviewSubmitSecs(2:end)));
    result.longestCallMs = max(frames.ReturnMs);
    if result.targets ~= count || ~isfinite(result.ptbHz) || result.ptbHz <= 0
        result.status = 'unqualified';
    end
    fprintf('Preflight %s. %d targets, %d outside half a refresh, %d preview skips.\n',...
        result.status,result.targets,result.violations,result.budgetSkipped)
end

function finishCheck(pres)
% Preserve a partial recording on an interrupted run.
    if ~isempty(pres.PresentationClock)
        pres.PresentationClock.EndSequence()
        pres.StopTiming()
    end
end
