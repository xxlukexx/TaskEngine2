function summary = summary_frame_timing(folder)
% Compare the main submission time with the nominal one-refresh budget.
% This can be rerun on timing.mat without opening the presenter or PTB.

    load(fullfile(folder, 'timing.mat'), 'raw', 'setup')
    frames = teFrameTiming(raw, setup.hz);
    names = unique(frames.Condition, 'stable');
    target = 1000 / setup.hz;

% Pool the two passes only after excluding each block's warm-up. Use the
% mean interval for throughput and medians for the typical cost of each call.

    summary = table(names, 'VariableNames', {'Condition'});
    for c = 1:numel(names)

        use = frames.Condition == names(c) & ~frames.Warmup;
        t = frames(use, :);
        summary.Frames(c) = height(t);
        summary.FPS(c) = 1000 / mean(t.FrameTime);
        summary.IntervalMs(c) = median(t.FrameTime);
        % A good average can conceal alternating short and long intervals.
        % Report the upper tail and the number of preview calls actually made.
        intervals = sort(t.FrameTime);
        summary.IntervalSDMs(c) = std(intervals);
        summary.WithinOneMs(c) = nnz(abs(intervals - target) <= 1);
        summary.P95Ms(c) = intervals(ceil(.95 * height(t)));
        summary.ShortIntervals(c) = nnz(t.RefreshIntervals < .5);
        summary.PreviewRequests(c) = nnz(isfinite(t.PreviewSubmitSecs));
        summary.PreviewSubmitMs(c) = median(t.PreviewSubmitMs, 'omitnan');
        summary.MainCompositeMs(c) = median(t.MainCompositeMs);
        summary.PreviewCompositeMs(c) = median(t.PreviewCompositeMs, 'omitnan');
        summary.PreviewWaitMs(c) = median(t.PreviousPreviewWaitMs, 'omitnan');
        summary.SubmitAfterStimMs(c) = median(t.SubmitAfterStimMs);
        summary.SubmitPastBudget(c) = nnz(t.SubmitAfterStimMs >= target);
        summary.LongIntervals(c) = nnz(t.RefreshIntervals >= 1.5);

    end
    writetable(summary, fullfile(folder, 'summary.csv'))
    disp(summary)

% Plot sorted intervals to show how often the budget is exceeded, even
% when the median alone looks acceptable. Keep the two clocks separate.

    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [0 0 1060 510]);
    cleanup = onCleanup(@() close(fig));
    fields = {'SubmitAfterStimMs', 'FrameTime'};
    labels = {'Time to next main flip request', 'Main stimulus onset interval'};
    for panel = 1:2

        subplot(1, 2, panel)
        hold on
        for c = 1:numel(names)

            use = frames.Condition == names(c) & ~frames.Warmup;
            ms = sort(frames.(fields{panel})(use));
            fraction = (1:numel(ms)) / numel(ms);
            plot(ms, 100 * fraction, 'LineWidth', 2)

        end
        xline(target, '--k', 'One refresh', 'HandleVisibility', 'off')
        title(labels{panel})
        xlabel('Milliseconds')
        ylabel('Cumulative percentage of frames')
        grid on
        legend(names, 'Location', 'southeast')

    end
    if setup.skipSyncTests
        sgtitle('Diagnostic run with relaxed PTB sync checks')
    else
        sgtitle('Task Engine frame timing')
    end
    print(fig, fullfile(folder, 'timing.png'), '-dpng', '-r120')

end
