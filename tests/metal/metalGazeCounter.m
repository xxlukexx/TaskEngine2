function metalGazeCounter(folder, camera, count, order)
% Encode the latest simulated gaze side in the top bit of every Gray ID.
% Compare ordinary last-frame polling to updating just before drawing.
% The replay schedule starts at a known local time in each block.
    if nargin < 3, count = 240; end
    % Optional profiling blocks use the same side changes and image IDs.
    % Modes 1/2 use the preview, 3/4 suppress its updates. Even modes
    % take an additional gaze sample immediately before deciding.
    profile = nargin >= 4;
    if ~profile, order = [1 2]; end
    validateattributes(order,{'double'},{'row','nonempty','integer','>=',1,'<=',4})
    validateattributes(count,{'double'},{'scalar','integer','>=',10,'<=',2000})
    assert(count * numel(order) <= 4095, 'Counter needs one bit for gaze side.')
    assert(isempty(Screen('Windows')))
    pres = tePresenter;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SetMonitorDiagonal(34,3440,1440,'inches')
    pres.MonitorNumber = 1;
    pres.SilentMode = true;
    pres.SkipSyncTests = false;
    pres.PreviewInWindow = true;
    pres.PreviewScale = .4;
    pres.PreviewMaxFPS = 30;
    pres.PreviewFlipMode = 'immediate';
    pres.OpenWindow
    pres.StartMetal(fullfile(folder,'native'))
    ptr = pres.WindowPtr;
    screen = Screen('Rect',ptr);
    unit = floor(.8 * screen(3) / 36);
    border = CenterRect([0 0 36*unit 6*unit], screen);
    inner = InsetRect(border, round(unit/2), round(unit/2));
    left = border(1) + (2:33) * unit;
    cells = [left; repmat(border(2) + unit, 1, 32); ...
        left + unit; repmat(border(4) - unit, 1, 32)];
    maxFrames = 4095;
    ids = uint16(0:8191);
    gray = bitxor(ids, bitshift(ids, -1));
    bits = false(16, numel(ids));
    bits([1 16], :) = true;
    for k = 1:13
        bits(k+1, :) = bitget(gray, 14-k);
    end
    bits(15, :) = bitget(ids, 1);
    bright = false(32, numel(ids));
    bright(1:2:end, :) = bits;
    bright(2:2:end, :) = ~bits;
    colours = repmat(20 + 210 * reshape(double(bright), 1, 32, []), 3, 1, 1);
    x = border(1) + mod((0:maxFrames) * 21, 35 * unit);
    marker = [x; repmat(border(4)+unit, 1, numel(x)); ...
        x + unit; repmat(border(4)+2*unit, 1, numel(x))];

    % Keep ID zero on screen until the Pixel is recording.
    drawTarget(ptr,border,inner,cells,colours(:,:,1),marker(:,1))
    pres.RefreshDisplay;
    if camera
        fclose(fopen(fullfile(folder,'ready'),'w'));
        deadline = GetSecs + 90;
        while ~isfile(fullfile(folder,'go'))
            assert(GetSecs < deadline)
            WaitSecs(.02);
        end
    end

    file = fullfile(folder,'timing.mat');
    pres.StartTiming(100,file,2)
    rows = nan(numel(order)*count,7);
    if profile
        decisions = nan(size(rows,1),8);
        progress = fopen(fullfile(folder,'progress.log'),'a','n','UTF-8');
        closeProgress = onCleanup(@() fclose(progress));
    end
    for block = 1:numel(order)
        % Reset replay between blocks. The initial left sample is a
        % baseline. Report latency from each subsequent change of side.
        mode = order(block);
        fresh = ismember(mode,[2 4]);
        if profile
            fprintf(progress,'Block %d/%d mode %d\n',block,numel(order),mode);
            tracker = teProfileReplay(120);
        else
            tracker = teEyeTracker_replay(120);
        end
        pres.EyeTracker = tracker;
        seconds = (0:count*6)' / 120;
        x = .25 + .5 * mod(floor((0:count*6)' / 17),2);
        y = .5 * ones(size(x));
        samples = table(seconds,x,y);
        start = tracker.StartReplay(samples);
        origin = tracker.Notepad.Replay(end).TESeconds;
        tracker.Update
        pres.Animating = true;
        for j = 1:count
            if profile, loopStart = GetSecs; end
            if fresh, tracker.Update, end
            if profile, decisionStart = GetSecs; end
            sample = tracker.GetGazeLatest();
            right = sample(2) > .5;
            id = (block-1)*count + j + 4096*right;
            if profile
                % Save the poll before RefreshDisplay polls again.
                poll = tracker.PollStart;
                stored = tracker.PollEnd;
                drawStart = GetSecs;
            end
            drawTarget(ptr,border,inner,cells,colours(:,:,id+1),marker(:,j))
            if mode <= 2
                [~,shown] = pres.RefreshDisplay;
            else
                [~,shown] = pres.RefreshDisplay('noPreviewFlip');
            end
            if profile
                decisions((block-1)*count+j,:) = [mode origin poll stored ...
                    loopStart decisionStart drawStart GetSecs];
            end
            rows((block-1)*count+j,:) = [block j id start sample(1:2) shown];
        end
        pres.Animating = false;
        drawTarget(ptr,border,inner,cells,colours(:,:,1),marker(:,1))
        pres.RefreshDisplay;
        WaitSecs(.3);
    end
    fclose(fopen(fullfile(folder,'finished'),'w'));
    pres.StopTiming()
    [~,frames] = teReviewTiming(file);
    % The task received an estimate. Score the counter with actual onsets.
    presented = frames.VBLSecs(frames.Animating==1);
    assert(numel(presented)==size(rows,1))
    returned = rows(:,7);
    rows(:,7) = presented;
    results = array2table(rows, 'VariableNames', ...
        {'Block','Frame','Code','Start','SampleTE','X','Presented'});
    results.ReturnedSecs = returned;
    writetable(results,fullfile(folder,'input.csv'))
    if profile
        trace = array2table(decisions,'VariableNames',{'Mode','OriginTE', ...
            'Poll','Stored','LoopStart','Decision','DrawTarget','Returned'});
        writetable([results trace],fullfile(folder,'decisions.csv'))
        save(fullfile(folder,'decisions.mat'),'results','trace','order')
    end
    writetable(frames,fullfile(folder,'frames.csv'))
end

function drawTarget(ptr, border, inner, cells, colours, marker)
% Keep the surround dark so the decoder can locate the outer rectangle.

    Screen('FillRect', ptr, 48)
    Screen('FillRect', ptr, 240, border)
    Screen('FillRect', ptr, 12, inner)
    Screen('FillRect', ptr, colours, cells)
    Screen('FillRect', ptr, [80 195 225], marker)

end
