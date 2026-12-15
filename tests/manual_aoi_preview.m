function result = manual_aoi_preview()
% Compare identical preview composites with and without the AOI layer.
% Read back the preview buffer only in this diagnostic. GPU readback
% would change the timing of real trials.
    assert(isequal(Screen('Screens'),0) && isempty(Screen('Windows')))
    pres = tePresenter('adult');
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.OpenWindow
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.22,.45,.02)
    pres.EyeTracker = tracker;
    pres.RefreshDisplay();
    tracker.AddAoI([.1 .25 .4 .75],'LEFT')
    WaitSecs(.05)
    pres.UpdateEyeTracker()
    pres.RefreshDisplay();
    pres.UpdatePreview()

    % Clearing the collection must take effect even if the next task
    % skips the eye tracker drawing step with the gofast option.
    result.active = countPixels(pres);
    tracker.AOIs.Clear();
    result.areas = tracker.AOIs.Count;
    result.beforeUpdate = countPixels(pres);
    pres.UpdateEyeTracker()
    result.afterUpdate = countPixels(pres);

    % The next task can define a fresh overlay in the same window.
    tracker.AddAoI([.6 .25 .9 .75],'RIGHT')
    WaitSecs(.05)
    pres.UpdateEyeTracker()
    result.next = countPixels(pres);
    disp(result)
    assert(result.active>0 && result.next>0,'Expected visible AOI overlays.')
    assert(result.areas==0 && result.beforeUpdate==0 && result.afterUpdate==0, ...
        'Empty AOI collection still affects the preview.')
end

function pixels = countPixels(pres)
% Do not update gaze, timing or any other layer between the two samples.
    ptr = pres.PreviewWindowPtr;
    pres.UpdateLayerVisibility('et_aois','preview',false)
    Screen('FillRect',ptr,0)
    pres.CompositePreviewWindow()
    reference = Screen('GetImage',ptr,[],'drawBuffer');

    pres.UpdateLayerVisibility('et_aois','preview',true)
    Screen('FillRect',ptr,0)
    pres.CompositePreviewWindow()
    image = Screen('GetImage',ptr,[],'drawBuffer');
    pixels = nnz(any(reference~=image,3));
end
