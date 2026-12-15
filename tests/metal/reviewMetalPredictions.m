function [summary,linked] = reviewMetalPredictions(folder)
% Check a Metal rehearsal against drawable confirmations, then separate
% ordinary RefreshDisplay calls from queued PlaySequence frames. Pass the
% battery folder after shutdown. Accept both master and GEN2020 layouts.

    native = readtable(fullfile(folder,'metal','frames.csv'));
    assert(all(native.Callback==1 & native.Presented>0) && ...
        all(diff(native.Presented)>0),'Missing or unordered native confirmations.')
    files = dir(fullfile(folder,'**','timing.mat'));
    assert(~isempty(files),'No task timing recordings.')
    used = false(height(native),1);
    observations = cell(numel(files),1);
    markers = cell(numel(files),1);

    for k = 1:numel(files)
        file = fullfile(files(k).folder,files(k).name);
        [~,f,e,q] = teReviewTiming(file);
        assert(q.invalid==0 && q.overflow==0 && abs(q.intervalSecs-.010)<1e-8)
        if isempty(f), continue, end

        % Native CSV stores nanosecond precision. Match each recording
        % with its contiguous submissions, including confirmed boundaries.
        first = find(abs(native.Presented-f.VBLSecs(1))<1e-7);
        assert(isscalar(first))
        rows = first+(0:height(f)-1)';
        assert(~any(used(rows)) && all(abs(native.Presented(rows)-f.VBLSecs)<1e-7))
        used(rows) = true;

        % Older synchronous files have no predicted returns.
        if ismember('PredictionSecs',f.Properties.VariableNames)
            hasID = f.MetalFrameID>0;
            assert(all(f.MetalFrameID(hasID)==rows(hasID)))
            predicted = isfinite(f.PredictionSecs);
            assert(all(hasID(predicted)) && ...
                isequal(predicted,isfinite(f.PredictionErrorMs)))
            delta = f.VBLSecs(predicted)-f.PredictionSecs(predicted);
            assert(all(abs(1000*delta-f.PredictionErrorMs(predicted))<1e-6))
            assert(all(abs(f.FlipTE(predicted)-f.ReturnedTE(predicted)-delta)<1e-6))
        else
            f.PredictionErrorMs = nan(height(f),1);
        end

        % Include intentional holds within animations. These are observed
        % intervals, not necessarily missed deadlines. Exclude transitions
        % between owners, animation blocks and presentation modes.
        ordinary = isfinite(f.MainWaitSecs);
        active = ordinary & f.Animating==1;
        pair = active(1:end-1) & active(2:end) & ...
            diff(f.Owner)==0 & f.FirstInBlock(2:end)==0;
        interval = [nan;1000*diff(f.VBLSecs)];
        interval(~[false;pair]) = nan;
        task = f.Task;
        task(ismissing(task) | strlength(task)==0) = "(session)";
        observations{k} = table(task,ordinary,interval,f.PredictionErrorMs, ...
            1000*(f.VBLSecs-f.FinishedSecs),'VariableNames', ...
            {'Task','Ordinary','IntervalMs','ErrorMs','LeadMs'});

        % Exact timestamp links only. Unlinked command markers and movie
        % timestamps cannot establish the onset of a particular frame.
        match = isfinite(e.Presentation);
        index = e.Presentation(match);
        markers{k} = table(task(index),rows(index),ordinary(index), ...
            f.PredictionErrorMs(index),1000*(e.DispatchSecs(match)-f.VBLSecs(index)), ...
            'VariableNames',{'Task','FrameID','Ordinary','ErrorMs','DispatchDelayMs'});
    end

    frames = vertcat(observations{:});
    linked = vertcat(markers{:});
    tasks = unique(frames.Task);
    summary = table(tasks,'VariableNames',{'Task'});
    for k = 1:numel(tasks)
        block = frames(frames.Task==tasks(k),:);
        dt = block.IntervalMs(isfinite(block.IntervalMs));
        predicted = isfinite(block.ErrorMs);
        events = linked(linked.Task==tasks(k) & isfinite(linked.ErrorMs),:);
        summary.Direct(k) = nnz(block.Ordinary);
        summary.Queued(k) = nnz(~block.Ordinary);
        summary.Pairs(k) = numel(dt);
        summary.ElapsedSecs(k) = sum(dt)/1000;
        summary.EffectiveHz(k) = 1000/mean(dt);
        summary.MedianMs(k) = median(dt);
        summary.Long(k) = nnz(dt>15);
        summary.Predictions(k) = nnz(predicted);
        summary.Early(k) = nnz(block.ErrorMs>5);
        summary.Late(k) = nnz(block.ErrorMs< -5);
        summary.MaxErrorMs(k) = max([nan;abs(block.ErrorMs)],[],'omitnan');
        summary.MedianLeadMs(k) = median(block.LeadMs(predicted));
        summary.LinkedPredictions(k) = height(events);
        summary.WrongEventRefresh(k) = nnz(abs(events.ErrorMs)>5);
    end
end
