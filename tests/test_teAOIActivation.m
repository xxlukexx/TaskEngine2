function tests = test_teAOIActivation
% Check that online hits start with a fresh dwell after activation.
    tests = functiontests(localfunctions);
end

function testRegistrationAndHistory(testCase)
    trackers = {teEyeTracker, teEyeTracker_replay(120)};
    for k = 1:numel(trackers)
        tracker = trackers{k};
        tracker.Valid = true;
        area = teAOI([.6 .2 1 .8]);
        area.Active = false;
        history = samples(teGetSecs - 1, .8);
        tracker.StoreNewGaze(history);
        tracker.AOIs('peripheral') = area;
        verifyFalse(testCase, area.Active)
        verifyFalse(testCase, area.Hit)
        verifyEqual(testCase, area.InAOI(:,[2 8]), [1 0])
        area.Active = true;
        verifyFalse(testCase, area.Hit)
        tracker.UpdateAOIs(samples(area.Onset, .8))
        verifyTrue(testCase, area.Hit)
        area.Active = false;
        verifyFalse(testCase, area.Hit)
        verifyTrue(testCase, isfinite(area.Offset))
        area.Active = true;
        verifyFalse(testCase, area.Hit)
        verifyEqual(testCase, area.InAOI(:,8), [0; 1])
        verifyEqual(testCase, tracker.Buffer, history)
    end
end

function testDwellAt120Hz(testCase)
    area = teAOI([.6 .2 1 .8], .024);
    time = area.Onset + (0:3)' / 120;
    area.ReceiveGaze(samples(time(1:3), .8))
    verifyFalse(testCase, area.Hit)
    area.ReceiveGaze(samples(time(4), .8))
    verifyTrue(testCase, area.Hit)
    [hit, entered, duration] = area.HasGaze();
    verifyTrue(testCase, hit)
    verifyEqual(testCase, entered, time(1))
    verifyEqual(testCase, duration, .025, 'AbsTol', 1e-6)
end

function testBreaksAndSingleEye(testCase)
    area = teAOI([.6 .2 1 .8], .05);
    time = area.Onset + (0:20)' / 100;
    gaze = samples(time, .8);
    gaze(5, [4 19]) = 0;
    gaze(8, [2 17]) = .1;
    gaze(9:end, 4) = 0;
    area.ReceiveGaze(gaze(1:12,:))
    verifyFalse(testCase, area.Hit)
    area.ReceiveGaze(gaze(13:14,:))
    verifyTrue(testCase, area.Hit)
    area.ReceiveGaze(samples(time(15), NaN))
    verifyFalse(testCase, area.Hit)
    area.Reset()
    verifyEmpty(testCase, area.InAOI)
    verifyFalse(testCase, area.Hit)
    area.ReceiveGaze(samples(area.Onset, .8))
    verifyFalse(testCase, area.Hit)
end

function testPreActivationSamples(testCase)
    area = teAOI([.6 .2 1 .8], .024);
    time = area.Onset + [-.04; -.01; .001; .01; .02; .026];
    area.ReceiveGaze(samples(time(1:5), .8))
    verifyFalse(testCase, area.Hit)
    area.ReceiveGaze(samples(time(6), .8))
    verifyTrue(testCase, area.Hit)
    verifyEqual(testCase, area.InAOI(:,8), [0; 0; 1; 1; 1; 1])
end

function gaze = samples(time, x)
    xy = repmat([x .5], numel(time), 1);
    gaze = teConvertGaze(xy, time, 'xyt', 'taskengine2');
end
