function result = manual_pacing_comparison(folder, hz)
% Compare unscheduled and scheduled calls with preview enabled or suppressed.
% Use the same blank background and one pair of windows. Include first use,
% reverse the order on the second pass and retain raw data for every run.
% This measures software behaviour on a single panel with relaxed sync tests.

    assert(isequal(Screen('Screens'),0) && isempty(Screen('Windows')))
    assert(~isfolder(folder))
    mkdir(folder)
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.SetMonitorDiagonal(24,16,9,'inches')
    pres.OpenWindow()

    modes = ["scheduled","scheduledOff","defaultOff","default"];
    order = [modes,fliplr(modes),modes([3 1 4 2])]';
    result = table(order,'VariableNames',{'Mode'});
    count = 120;
    for k = 1:numel(order)
        mode = order(k);
        fprintf('Pacing %d/%d %s\n',k,numel(order),mode)
        file = fullfile(folder,sprintf('run_%02d.mat',k));
        pres.StartTiming(hz,file)
        options = {};
        if endsWith(mode,"Off"), options = {'noPreviewFlip'}; end
        [~, anchor] = pres.RefreshDisplay(options{:});
        if startsWith(mode,"scheduled")
            pres.PresentationClock.BeginSequence(anchor)
        end
        pres.Animating = true;
        for frame = 1:count
            pres.RefreshDisplay(options{:});
        end
        pres.Animating = false;
        pres.PresentationClock.EndSequence()
        pres.StopTiming()

        [~,frames,~,q] = teReviewTiming(file);
        assert(height(frames)==count+1 && q.invalid==0)
        dt = diff(frames.VBLSecs);
        f = frames(2:end,:);
        result.CallHz(k) = 1 / mean(dt);
        result.Long(k) = nnz(dt > 1.5/hz);
        result.Short(k) = nnz(dt < .5/hz);
        result.Targets(k) = q.targets;
        result.Outside(k) = q.violations;
        result.SubmittedLate(k) = nnz(f.SubmitMarginMs < 0);
        result.Preview(k) = nnz(isfinite(f.PreviewSubmitSecs));
        result.Suppressed(k) = nnz(f.BudgetSkipped);
        result.MedianWaitMs(k) = median(f.MainWaitMs);
        result.ClockHz(k) = 1 / q.medianIntervalSecs;
        result.ClockGaps(k) = q.clockGaps;
        if endsWith(mode,"Off"), assert(result.Preview(k) == 0), end
    end
    writetable(result,fullfile(folder,'pacing.csv'))
    disp(result)
end
