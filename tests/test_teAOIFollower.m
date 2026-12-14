function tests = test_teAOIFollower
% Verify the simulated observer without relying on display refresh timing.

    tests = functiontests(localfunctions);
end

function testLatencyAndDwell(testCase)
% The observer visits the newest target first and then the other active one.

    areas = teCollection('teAOI');
    areas('left') = teAOI([.1 .4 .3 .6]);
    right = teAOI([.7 .4 .9 .6]);
    areas('right') = right;
    observer = teAOIFollower(.25, .5, 0);
    t = right.Onset;
    [first, time] = observer.Samples(areas, 8, t);
    verifyEqual(testCase, time, t)
    verifyEqual(testCase, first, [.5 .5])
    [xy, time] = observer.Samples(areas, 8, t + 1.25);
    verifyEqual(testCase, time, t + (1:10)' / 8)
    verifyEqual(testCase, xy(:, 1), [.5; repmat(.8, 4, 1); repmat(.2, 4, 1); .8], ...
        'AbsTol', 1e-12)
    verifyEmpty(testCase, observer.Samples(areas, 8, t + 1.26))
end

function testPeripheralActivation(testCase)
% GAP adds the peripheral AOI before the peripheral stimulus becomes visible.

    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.2, .5, 0)
    tracker.UpdateWindowLimit(true, [40 20], [20 10])
    tracker.AOIs('centre') = teAOI([.4 .4 .6 .6]);
    peripheral = teAOI([.7 .4 .9 .6]);
    peripheral.Active = false;
    tracker.AOIs('peripheral') = peripheral;
    verifyFalse(testCase, peripheral.Active)
    peripheral.Active = true;
    anchor = teGetSecs(peripheral.Onset, 'reverse');
    before = tracker.UpdateGaze(anchor + .15);
    tracker.UpdateAOIs(before)
    verifyFalse(testCase, peripheral.Hit)
    after = tracker.UpdateGaze(anchor + .25);
    tracker.UpdateAOIs(after)
    verifyTrue(testCase, peripheral.Hit)
    verifyEqual(testCase, after(end, 2), .8, 'AbsTol', 1e-12)
    verifyEqual(testCase, after(end, :), tracker.Buffer(end, :))
    first = find(peripheral.Buffer.InAOI, 1);
    delay = peripheral.Buffer.Time(first) - peripheral.Onset;
    verifyGreaterThanOrEqual(testCase, delay, .2)
    verifyLessThanOrEqual(testCase, delay, .2 + 1/120 + 1e-6)
end

function testJitterAndPolling(testCase)
% Polling at different rates must give the same samples for a static scene.

    areas = teCollection('teAOI');
    target = teAOI([.1; .3; .3; .7]);
    areas('target') = target;
    t = target.Onset;
    a = teAOIFollower(0, .4, .1);
    b = teAOIFollower(0, .4, .1);
    state = rng;
    a.Samples(areas, 100, t);
    b.Samples(areas, 100, t);
    batch = a.Samples(areas, 100, t + 1);
    early = b.Samples(areas, 100, t + .5);
    late = b.Samples(areas, 100, t + 1);
    verifyEqual(testCase, rng, state)
    verifyEqual(testCase, batch, [early; late])
    verifyGreaterThan(testCase, std(batch(:, 1)), 0)
    verifyTrue(testCase, all(abs(batch - [.2 .5]) <= [.02 .04], 'all'))
    areas.Clear()
    verifyEqual(testCase, a.Samples(areas, 100, t + 1.01), [.5 .5])
end

function testExclusiveSource(testCase)
% Keep synthetic sessions distinguishable and refuse conflicting input.

    tracker = teEyeTracker_replay;
    tracker.FollowAOIs()
    verifyTrue(testCase, isfield(tracker.Data.Notepad, 'FollowAOIs'))
    verifyError(testCase, @() tracker.FollowAOIs(), 'teEyeTracker_replay:Mode')
    verifyError(testCase, @() tracker.StartReplay(table()), 'teEyeTracker_replay:Pending')
end
