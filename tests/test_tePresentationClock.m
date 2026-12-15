function tests = test_tePresentationClock
% Check scheduling and event ownership without opening a PTB window.
    tests = functiontests(localfunctions);
end

function testAbsoluteSchedule(testCase)
    for hz = [59.94 60 75 100 120]
        clock = tePresentationClock(hz);
        clock.BeginSequence(10)
        targets = nan(1000,1);
        for k = 1:1000
            [target, when] = clock.NextFlip();
            targets(k) = target;
            assert(abs(when - (target - .5/hz)) < 1e-12)
            clock.Advance(target + .001)
        end
        verifyEqual(testCase,targets,10 + (1:1000)'/hz,'AbsTol',1e-12)
        clock.EndSequence()
        clock.BeginSequence(999)
        verifyEqual(testCase, clock.NextIndex, 1)
        verifyEqual(testCase, clock.Sequence, 2)
    end
end

function testOverrunAndEarlyReturn(testCase)
    clock = tePresentationClock(100);
    clock.BeginSequence(1)
    clock.Advance(1.03)
    verifyEqual(testCase, clock.NextIndex, 4)
    clock.Advance(1.032)
    verifyEqual(testCase, clock.NextFlip(), 1.05, 'AbsTol', 1e-12)
    verifyTrue(testCase, clock.PreviewFits(1.04, 1.05))
    verifyFalse(testCase, clock.PreviewFits(1.046, 1.05))
    clock.ReserveSecs = inf;
    verifyFalse(testCase, clock.PreviewFits(1, 1.05))
end

function testRecordAndReopen(testCase)
    file = [tempname '.mat'];
    cleanup = onCleanup(@() delete(file));
    setup = struct('clockStatus','unavailable','overflow',0,'skipSyncTests',1);
    clock = tePresentationClock(100, file, setup);
    values = nan(1,29);
    values([1 5 6 7 8 13]) = [1 1.01 1.01 201 1.012 0];
    clock.Record([], [], values)
    clock.BeginSequence(10)
    for k = 1:4
        % Simulate a true 50 fps loop on an intended 100 Hz display.
        vbl = 10 + k * .02;
        values([1 4 5 6 7 8 13]) = ...
            [vbl-.02 clock.NextFlip() vbl vbl 300+k vbl+.001 1];
        clock.Record('gap','a',values)
    end
    clock.Dispatch('gap','a','past','log',301,11,11.002)
    clock.Dispatch('gap','b','other','log',301,12,12.001)
    clock.EndSequence()
    clock.Save()
    [s,f,e,q] = teReviewTiming(file);
    verifyEqual(testCase, s.Calls, [1;4])
    verifyEqual(testCase, s.Late, [0;4])
    verifyEqual(testCase, f.TargetIndex, [nan;1;3;5;7])
    verifyEqual(testCase, e.Presentation, [2;nan])
    verifyEqual(testCase, q.status, 'unqualified')
    verifyEqual(testCase, q.violations, 4)
    verifyEqual(testCase, q.estimatedMissed, 4)
    verifyEqual(testCase, s.EstimatedMissed, [nan;4])
    verifyTrue(testCase, all(isnan(f.PredictedSecs)))

    refresh = table([10;10.01;10.02;10.04;10.05], 'VariableNames', {'OutputSecs'});
    save(file, 'refresh', '-append')
    [~,f,~,q] = teReviewTiming(file,.001);
    verifyEqual(testCase, q.clockGaps, 1)
    verifyEqual(testCase, f.PredictedSecs(2), 10.02)
    verifyTrue(testCase, isnan(f.PredictedSecs(end)))
end

function testPredictionAndDelayedConfirmation(testCase)
% One late drawable changes the measured onset but not the supplied marker.
    file = [tempname '.mat'];
    cleanup = onCleanup(@() delete(file));
    setup = struct('clockStatus','unavailable','skipSyncTests',0);
    clock = tePresentationClock(100,file,setup);
    values = nan(1,29);
    values([1 5 6 7 8 13]) = [10 10.01 10.01 1010.01 10.002 0];
    clock.Record('faceerp','a',values,41,true)
    clock.Dispatch('faceerp','a','face','log',1010.01,10.003,10.004)
    verifyError(testCase,@() clock.Confirm(42,10.02),'tePresenter:Unconfirmed')
    verifyError(testCase,@() clock.Confirm(41,0),'tePresenter:Unconfirmed')
    clock.Confirm(41,10.02)
    verifyError(testCase,@() clock.Confirm(41,10.03),'tePresenter:Unconfirmed')
    clock.Save()
    [~,frames,events] = teReviewTiming(file);
    verifyEqual(testCase,frames.ReturnedTE,1010.01)
    verifyEqual(testCase,frames.PredictionSecs,10.01)
    verifyEqual(testCase,frames.FlipTE,1010.02,'AbsTol',1e-10)
    verifyEqual(testCase,frames.VBLSecs,10.02)
    verifyEqual(testCase,frames.StimSecs,10.02)
    verifyEqual(testCase,frames.PredictionErrorMs,10,'AbsTol',1e-8)
    verifyEqual(testCase,events.Presentation,1)
    verifyEqual(testCase,events.EventTE,1010.01)
end

function testEmptyRun(testCase)
    file = [tempname '.mat'];
    cleanup = onCleanup(@() delete(file));
    setup = struct('clockStatus','unavailable','skipSyncTests',0);
    clock = tePresentationClock(60, file, setup);
    clock.Save()
    [s,f,e,q] = teReviewTiming(file);
    verifyTrue(testCase, isempty(s) && isempty(f) && isempty(e))
    verifyEqual(testCase, q.status, 'unqualified')
end

function testClockGapsAndRateChanges(testCase)
    grid = [1;1.01;1.03;1.04;1.045;1.05];
    [estimated,quality] = teEstimateRefresh(grid, [1.009;1.023;1.044;2],.01,.001);
    verifyEqual(testCase,estimated,[1.01;nan;nan;nan])
    verifyEqual(testCase,quality.gaps,1)
    [estimated,quality] = teEstimateRefresh(flipud(grid),1.01,.01,.001);
    verifyFalse(testCase,quality.ordered)
    verifyTrue(testCase,isnan(estimated))
    verifyTrue(testCase,isnan(teEstimateRefresh(grid,1.009,.01,[])))
end

function testPreviewRecovery(testCase)
    clock = tePresentationClock(60);
    clock.BeginSequence(5)
    clock.ObservePreview(.030)
    verifyFalse(testCase,clock.PreviewFits(5,clock.NextFlip()))
    for k = 1:25
        clock.Advance(clock.NextFlip())
    end
    verifyTrue(testCase,clock.PreviewFits(clock.NextFlip()-1/60,clock.NextFlip()))
end

function testHalfRateIcon(testCase)
% Four on and four off calls, nominally 15 Hz at 120 updates per second.
% An actual call rate of 60 Hz halves the estimated onset frequency.
    file = [tempname '.mat'];
    cleanup = onCleanup(@() delete(file));
    setup = struct('clockStatus','unavailable','skipSyncTests',1);
    clock = tePresentationClock(120, file, setup);
    values = nan(1,29);
    states = [0 repmat([ones(1,4) zeros(1,4)],1,5) 0];
    for k = 1:numel(states)
        values([5 6 7 13 15 20]) = [k/60 k/60 k/60 0 states(k) 1];
        values(21) = k==1;
        clock.Record('vis_ss','a',values)
    end
    clock.Dispatch('vis_ss','a','ICON_ONSET_15HZ','log',2/60,2/60,2/60)
    clock.Dispatch('vis_ss','a','ICON_OFFSET','log',k/60,k/60,k/60)
    clock.Save()
    report = teTimingReport(file);
    verifyTrue(testCase,report.SustainedHalfRate && report.SustainedSlow)
    verifyTrue(testCase,report.RateWarning)
    verifyEqual(testCase,report.RequestedHz,15)
    verifyEqual(testCase,report.FlickerHz,7.5,'AbsTol',1e-10)
    [t,c] = review_vis_ss(file,15);
    verifyEqual(testCase,t.Outside,4)
    verifyEqual(testCase,t.CycleHz,7.5,'AbsTol',1e-10)
    verifyEqual(testCase,t.CallHz,60,'AbsTol',1e-10)
    verifyEqual(testCase,c.OnCalls,4*ones(4,1))
    verifyEqual(testCase,t.Cycles,4)
    [~,~,~,q] = teReviewTiming(file);
    verifyTrue(testCase,isnan(q.estimatedMissed))
end
