function [profile, changes, summary] = reviewMetalGaze(folder)
% Decompose synchronous gaze decisions recorded by metalGazeCounter.
% The first lateral sample and the latest sample used for a draw answer
% different questions. Measure response time from the former and sample
% age from the latter. Never infer a photon timestamp from this recording.

    saved = load(fullfile(folder,'decisions.mat'),'results','trace','order');
    data = load(fullfile(folder,'timing.mat'),'frames');
    native = readtable(fullfile(folder,'native','frames.csv'));
    stages = readtable(fullfile(folder,'native','stages.csv'));
    decision = [saved.results saved.trace];

    % Native row one is the guard before timing started. Every other row
    % must match the TE display timestamp, including the inter-block guards.
    assert(height(native)==height(data.frames)+1)
    assert(isequal(stages.Sequence,(1:height(native))'))
    assert(all(native.Callback==1 & native.Presented>0 & stages.Completed==1))
    assert(all(diff(native.Presented)>0))
    assert(all(abs(data.frames.VBLSecs-native.Presented(2:end))<1e-7))
    active = find(data.frames.Animating==1);
    frame = data.frames(active,:);
    metal = native(active+1,:);
    gpu = stages(active+1,:);
    assert(height(frame)==height(decision))
    assert(isequal(frame.VBLSecs,decision.Presented))
    assert(isequal(frame.ReplaySampleTE,decision.SampleTE))
    assert(isequal(decision.Mode,reshape(saved.order(decision.Block),[],1)))

    % The replay switches sides every 17 samples at 120 Hz. Recover the
    % scheduled sample index from its original clock anchor. Reject any
    % missing switch instead of assigning it to a later image.
    seconds = decision.SampleTE - decision.OriginTE;
    sample = round(120*seconds);
    assert(all(abs(seconds-sample/120)<1e-6))
    step = floor(sample/17);
    first = decision.Frame==1;
    assert(all(step(first)==0))
    advance = [0;diff(step)];
    assert(all(ismember(advance(~first),[0 1])))
    assert(isequal(decision.X,.25+.5*mod(step,2)))
    assert(isequal(decision.Code,(1:height(frame))'+4096*mod(step,2)))
    selected = ~first & advance==1;

    % Successive boundaries partition time from poll to reported display.
    % OpenGL readback also waits for any unfinished PTB drawing.
    times = [decision.Poll decision.Stored decision.Decision decision.DrawTarget ...
        frame.EntrySecs frame.DrawStartSecs frame.CompositeStartSecs frame.SubmitSecs ...
        gpu.ReadStart gpu.ReadEnd gpu.Published gpu.Received gpu.Uploaded ...
        metal.Start metal.Acquired metal.Commit gpu.GPUStart gpu.GPUEnd metal.Presented];
    assert(all(isfinite(times),'all') && all(diff(times,1,2)>=0,'all'))
    stagesMs = array2table(1000*diff(times,1,2),'VariableNames', ...
        {'PollMs','StoredToDecisionMs','DecisionMs','TargetDrawMs','SetupMs', ...
        'DrawMs','CompositeMs','BeginReadMs','ReadbackMs','PublishMs', ...
        'HandoffMs','UploadMs','BeforeDrawableMs','DrawableMs','EncodeMs', ...
        'CommitToGPUMs','GPUExecutionMs','GPUToDisplayMs'});
    profile = [decision(:,{'Block','Frame','Mode','Code'}) stagesMs];
    profile.PollToDisplayMs = 1000*(metal.Presented-decision.Poll);
    profile.SampleAgeMs = 1000*(metal.Presented-decision.Start-sample/120);
    profile.IntervalMs = [nan;1000*diff(metal.Presented)];
    profile.IntervalMs(first) = nan;

    % These overlap the stages above or happen after display. Keep them
    % separate so preview work and blocking waits are never counted twice.
    profile.PreviewMs = 1000*(frame.PreviewSubmittedSecs-frame.PreviewStartSecs);
    profile.WaitMs = 1000*(frame.MainReturnedSecs-frame.MainWaitSecs);
    profile.CallbackMs = 1000*(metal.Notified-metal.Presented);
    profile.ReturnAfterDisplayMs = 1000*(decision.Returned-metal.Presented);
    changes = profile(selected,:);
    due = decision.Start(selected)+step(selected)*17/120;
    changes.ChangeToPollMs = 1000*(decision.Poll(selected)-due);
    changes.ResponseMs = 1000*(metal.Presented(selected)-due);
    assert(all(changes.ChangeToPollMs>=0))

    modes = unique(decision.Mode);
    stats = nan(numel(modes),7);
    for k = 1:numel(modes)
        trials = changes.ResponseMs(changes.Mode==modes(k));
        block = profile(profile.Mode==modes(k),:);
        intervals = block.IntervalMs(isfinite(block.IntervalMs));
        stats(k,:) = [height(block),numel(trials),prctile(trials,[50 95]), ...
            median(block.SampleAgeMs),1000/mean(intervals),nnz(intervals>25)];
    end
    summary = [table(modes), array2table(stats,'VariableNames', ...
        {'Frames','Changes','MedianResponseMs','P95ResponseMs','MedianAgeMs', ...
        'UpdatesPerSecond','Over25Ms'})];
end
