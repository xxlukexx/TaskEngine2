function vars = teFixation(pres, varargin)
% Show an attention getter and record how this fixation ended.
% Offset is the last fixation flip, or the decision time if no frame ran.

    vars = struct('onset', NaN, 'offset', NaN, 'skipped', false, 'reason', '');
    
    parser = inputParser;
    parser.addParameter('x', [], @(x) isnumeric(x) && isscalar(x) && x > 0);
    parser.addParameter('y', [], @(x) isnumeric(x) && isscalar(x) && x > 0);
    parser.addParameter('useeyetracker', false, @(x) islogical(x) && isscalar(x));
    parser.addParameter('transparentbg', false, @(x) islogical(x) && isscalar(x));    
    parser.parse(varargin{:});
    x = parser.Results.x;
    y = parser.Results.y;
    useET = parser.Results.useeyetracker;
    transBG = parser.Results.transparentbg;
    
    % if either/all [x, y] are empty, use the centre of the screen
    if isempty(x) || isempty(y)
        [x, y] = pres.DrawingCentre;
    end
    
    % update keyboard
    pres.KeyUpdate
    
    % get stim
    fix_img = pres.Stim.LookupRandom('Keys', 'fix_img');
    fix_snd = pres.Stim.LookupRandom('Keys', 'fix_snd');    
    
    % set size/pos
    size_min = 3;
    size_max = 5;
    rect = teRectFromDims(x, y, size_min, size_min);
    
    % AOI
    if useET
        aoi_rect_cm = teRectFromDims(x, y, size_max, size_max);
        aoi_rect_rel = pres.ScaleRect(aoi_rect_cm, 'cm2rel');
        aoi = teAOI(aoi_rect_rel, .050);
        % Preloading the sound can take longer than the dwell threshold.
        % A look can qualify only after the first fixation frame.
        aoi.Active = false;
        pres.EyeTracker.AOIs('fixation') = aoi;
    end
    
    % keyframes
    kf = teKeyFrame;
    kf.Duration = 0.66;
    kf.Loop = true;
    kf.AddTimeValue(0.00, size_min);
    kf.AddTimeValue(0.50, size_max);
    kf.AddTimeValue(1.00, size_min);
    
    % if keep transparent background, take a copy of the current screen
    if transBG
        pres.RefreshDisplay;
        tex_bg = Screen('OpenOffscreenWindow', pres.PTBWindowPtr,...
            [], [0, 0, pres.Resolution]);
        Screen('CopyWindow', pres.CurrentDrawing, tex_bg);
%         img_bg = Screen('GetImage', tex_bg);
%         stim_bg = teStim;
%         stim_bg.ImportImage(img_bg);
%         Screen('CopyWindow', pres.WindowPtr, tex_bg);
    end
    
    % animation loop
    flipTime = nan;
    firstFrame = true;
    hasGaze = false;
    pres.KeyFlush
    pres.KeyUpdate
    pres.PlayStim(fix_snd);
    while ~hasGaze && ~pres.KeyPressed(pres.KB_MOVEON) &&...
            ~pres.ExitTrialNow && ~pres.SkipAllFixations
        
        % draw
        if transBG
            Screen('DrawTexture', pres.WindowPtr, tex_bg);
%             pres.DrawStim(stim_bg)
        end
        pres.DrawStim(fix_img, rect)
        % The first onset activates the AOI and starts the keyframe
        % clock. Neither should run before the participant sees the image.
        if firstFrame
            flipTime = pres.RefreshDisplay('confirmed');
        else
            flipTime = pres.RefreshDisplay;
        end
        
        % update time if first frame
        if firstFrame
            % send event
            if useET, aoi.Active = true; end
            vars.onset = pres.SendRegisteredEvent('GC_FIXATION_ONSET', flipTime);
            % set key frame start time
            kf.StartTime = flipTime;
            % set first frame flag to false
            firstFrame = false;
        end
        
        % update size
        newSize = kf.Value;
        rect = teRectFromDims(x, y, newSize, newSize);                                                                                                  
        
        % check gaze
        if useET
            hasGaze = aoi.Hit;
        end
        
    end
    
    % if the fixation has been skipped, the time of the last flip
    % (flipTime) may be missing. In that case, set it to the current time
    % (since no stimuli have been displayed, this is the best estimate of
    % when the fixation ended - even though it never really began)
    if isnan(flipTime), flipTime = teGetSecs; end
    
    % Give an experiment exit precedence over a simultaneous keypress.
    if pres.ExitTrialNow
        vars.reason = 'exit';
        marker = 'GC_FIXATION_SKIPPED_EXIT';
    elseif pres.SkipAllFixations
        vars.reason = 'skip_all';
        marker = 'GC_FIXATION_SKIPPED_ALLFIX';
    elseif pres.KeyPressed(pres.KB_MOVEON)
        vars.reason = 'manual';
        marker = 'GC_FIXATION_SKIPPED_MOVEON';
    else
        vars.reason = 'gaze';
    end
    vars.skipped = ~strcmp(vars.reason, 'gaze');
    if vars.skipped
        % Preserve the existing skip marker convention.
        pres.SendRegisteredEvent('SKIPPED', flipTime - .05);
        pres.SendEvent(marker, flipTime - .05, 'log');
    end
    vars.offset = pres.SendRegisteredEvent('GC_FIXATION_OFFSET', flipTime);
    pres.AddLog('source', 'teFixation', 'topic', 'fixation_log_data', ...
        'timestamp', vars.offset, 'onset', vars.onset, 'offset', vars.offset, ...
        'skipped', vars.skipped, 'reason', vars.reason);

    % delete AOI
    if useET
        pres.EyeTracker.AOIs.RemoveItem('fixation');
    end
    
    % flush keyboard
    pres.KeyFlush
    pres.KeyUpdate
    
end
        
        
  