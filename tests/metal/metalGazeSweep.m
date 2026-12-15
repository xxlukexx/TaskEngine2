function metalGazeSweep(folder)
% Measure the display delay when MATLAB selects an existing TE image.
% All requests wait for a confirmed display time. The first block measures
% replay responses. The second deliberately changes the submission phase.
% This diagnostic bypasses normal drawing, preview, keyboard and audio.

    assert(isempty(Screen('Windows')))
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SetMonitorDiagonal(34,3440,1440,'inches')
    pres.MonitorNumber = 1;
    pres.SilentMode = true;
    pres.SkipSyncTests = false;
    pres.PreviewInWindow = true;
    pres.PreviewScale = .4;
    pres.LightPatchEnabled = true;
    pres.OpenWindow
    pres.StartMetal(fullfile(folder,'native'))

    % Cache two complete main-screen composites. Warm both slots before
    % timing selections so no measured request uploads a new texture.
    ptr = pres.WindowPtr;
    for side = 1:2
        x = 860 + (side-1)*1720;
        Screen('FillRect',ptr,48)
        Screen('FillRect',ptr,220,[x-100 620 x+100 820])
        pres.StageMetalFrame(side,false)
    end
    for k = 1:20
        teMetal('play',1+mod(k,2))
        assert(teMetal('wait') > 0)
    end

    % As in metalGazeCounter, a new gaze side becomes due every 17 samples.
    % Only the selected side depends on gaze. Do not prequeue any decisions.
    tracker = teProfileReplay(120);
    pres.EyeTracker = tracker;
    index = (0:7200)';
    samples = table(index/120,.25+.5*mod(floor(index/17),2),.5*ones(size(index)), ...
        'VariableNames',{'seconds','x','y'});
    count = 960;
    rows = nan(count,6);
    start = tracker.StartReplay(samples);
    origin = tracker.Notepad.Replay(end).TESeconds;
    for j = 1:count
        tracker.Update
        sample = tracker.GetGazeLatest();
        side = 1 + double(sample(2)>.5);
        submitted = GetSecs;
        teMetal('play',side)
        shown = teMetal('wait');
        rows(j,:) = [start, sample(1)-origin, tracker.PollStart, side, submitted, shown];
    end
    gaze = array2table(rows,'VariableNames', ...
        {'Start','SampleSeconds','Poll','Side','Submitted','Presented'});
    writetable(gaze,fullfile(folder,'cached.csv'))

    % Balance early and late requests. Generate 80 randomised repetitions
    % of ten target times after the preceding presentation. Analyse the
    % actual commit times since thread wake-up and GPU costs vary.
    stream = RandStream('mt19937ar','Seed',2026);
    [~,order] = sort(rand(stream,10,80));
    delay = (order(:)-1)*.001;
    sweep = nan(numel(delay),4);
    teMetal('play',1)
    previous = teMetal('wait');
    for j = 1:numel(delay)
        WaitSecs('UntilTime',previous+delay(j));
        submitted = GetSecs;
        teMetal('play',1+mod(j,2))
        shown = teMetal('wait');
        sweep(j,:) = [previous delay(j) submitted shown];
        previous = shown;
    end
    phases = array2table(sweep,'VariableNames', ...
        {'Previous','Delay','Submitted','Presented'});
    writetable(phases,fullfile(folder,'sweep.csv'))

    % Separate preparation cost from the cost of waiting for a result.
    % Compare two wait policies, each with early and later polling.
    % The late poll is 7 ms after the last confirmed presentation.
    % Always drain the pending selection before the next block.
    order = [1 2 4 3 2 3 1 4 3 4 2 1 4 1 3 2];
    count = 180;
    records = nan(numel(order)*count,10);
    progress = fopen(fullfile(folder,'progress.log'),'a','n','UTF-8');
    closeProgress = onCleanup(@() fclose(progress));
    for block = 1:numel(order)
        mode = order(block);
        pipeline = ismember(mode,[2 4]);
        later = mode >= 3;
        fprintf(progress,'Block %d/%d mode %d\n',block,numel(order),mode);
        tracker = teProfileReplay(120);
        pres.EyeTracker = tracker;
        start = tracker.StartReplay(samples);
        origin = tracker.Notepad.Replay(end).TESeconds;
        teMetal('select',1)
        confirmed = teMetal('wait');
        if pipeline
            teMetal('select',1)
        end
        for j = 1:count
            if later, WaitSecs('UntilTime',confirmed+.007); end
            tracker.Update
            sample = tracker.GetGazeLatest();
            side = 1 + double(sample(2)>.5);
            submitted = GetSecs;
            teMetal('select',side)
            k = (block-1)*count+j;
            records(k,1:9) = [block j mode start sample(1)-origin ...
                tracker.PollStart side confirmed submitted];
            confirmed = teMetal('wait');
            if ~pipeline || j > 1
                records(k-pipeline,10) = confirmed;
            end
        end
        if pipeline, records(k,10) = teMetal('wait'); end
    end
    selections = array2table(records,'VariableNames',{'Block','Frame','Mode', ...
        'Start','SampleSeconds','Poll','Side','LastConfirmed','Submitted','Presented'});
    writetable(selections,fullfile(folder,'selections.csv'))
end
