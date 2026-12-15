function result = reviewMetalGap(folder)
% Compare replayed gaze, GAP's reward decision, the GStreamer call and the
% first following draw. The first lateral sample precedes AOI dwell and
% may differ from the sample that actually triggered the hit.

    file = dir(fullfile(folder,'**','eyetracking_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder,file.name),'eyetracker');
    tracker = saved.eyetracker;
    if isa(tracker,'uint8'), tracker = getArrayFromByteStream(tracker); end
    assert(strcmp(tracker.TrackerType,'replay'))
    gaze = tracker.Buffer;
    report = readtable(fullfile(folder,'report.csv'),'TextType','string');
    runs = report.Folder(report.Task=="gap" & report.Status=="recorded");
    assert(~isempty(runs))
    rows = nan(numel(runs),6);

    for k = 1:numel(runs)
        run = fullfile(folder,runs(k));
        data = load(fullfile(run,'timing.mat'),'events','frames');
        operator = load(fullfile(run,'operator.mat'),'gapPlayback');
        ps = data.events.EventTE(strcmp(data.events.Event,'GAP_PS_ONSET'));
        reward = data.events(strcmp(data.events.Event,'GAP_PS_GAZE'),:);
        assert(isscalar(ps) && height(reward)==1)
        frame = find(data.frames.EntrySecs >= reward.ReturnSecs,1);
        assert(~isempty(frame) && data.frames.BufferedStimuli(frame)>0)
        entry = data.frames.EntrySecs(frame);
        onset = data.frames.VBLSecs(frame);
        sound = operator.gapPlayback;
        sound = sound(sound(:,1)>=reward.ReturnSecs & sound(:,2)<=entry,:);
        assert(height(sound)==1)
        lateral = find(gaze(:,1)>=ps & gaze(:,1)<=reward.EventTE & abs(gaze(:,2)-.5)>.15,1);
        if ~isempty(lateral)
            rows(k,1) = reward.EventTE - gaze(lateral,1);
            rows(k,2) = data.frames.FlipTE(frame) - gaze(lateral,1);
        end
        rows(k,3:6) = [diff(sound), entry-reward.DispatchSecs, ...
            onset-entry, onset-reward.DispatchSecs];
    end
    result = [table(runs), array2table(1000*rows, 'VariableNames', ...
        {'ShiftToDecisionMs','ShiftToDisplayMs','PlayStimMs', ...
        'DispatchToEntryMs','EntryToDisplayMs','DispatchToDisplayMs'})];
end
