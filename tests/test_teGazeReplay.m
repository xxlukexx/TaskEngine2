function tests = test_teGazeReplay
% Check scheduled gaze at exact boundaries without a presentation window.

    tests = functiontests(localfunctions);
end

function testPollingAndAOI(testCase)
% Cross both edges of the AOI and a dropout in a single delayed poll.

    tracker = teEyeTracker_replay(100);
    area = teAOI([.25 .25 .75 .75]);
    tracker.AOIs('centre') = area;
    seconds = [0; .01; .02; .03; .20];
    x = [.2; .25; .75; nan; .8];
    y = [.5; .5; .5; nan; .5];
    start = tracker.StartReplay(table(seconds, x, y), GetSecs + 1);
    verifyEmpty(testCase, tracker.UpdateGaze(start - .001))
    verifyFalse(testCase, tracker.HasGaze)

    first = tracker.UpdateGaze(start);
    tracker.UpdateAOIs(first)
    verifyFalse(testCase, area.Hit)
    verifyEmpty(testCase, tracker.UpdateGaze(start + .009))
    entry = tracker.UpdateGaze(start + .01);
    tracker.UpdateAOIs(entry)
    verifyTrue(testCase, area.Hit)
    verifyEmpty(testCase, tracker.UpdateGaze(start + .01))

    later = tracker.UpdateGaze(start + .20);
    tracker.UpdateAOIs(later)
    verifyEqual(testCase, size(later), [3 33])
    verifyTrue(testCase, tracker.Finished)
    verifyFalse(testCase, area.Hit)
    verifyEmpty(testCase, tracker.UpdateGaze(start + 1))
    verifyEqual(testCase, tracker.Buffer(:, 1), tracker.Notepad.Replay.TESeconds + seconds)
    verifyEqual(testCase, area.Buffer.Time, tracker.Buffer(:, 1))
    verifyEqual(testCase, area.Buffer.InAOI, [0; 1; 1; 0; 0])
    verifyEqual(testCase, area.Buffer.Valid, [1; 1; 1; 0; 1])
end

function testWindowLimitsAndNewAOI(testCase)
% Adding the second AOI polls the tracker while samples are pending.

    tracker = teEyeTracker_replay;
    tracker.UpdateWindowLimit(true, [40 20], [20 10])
    left = teAOI([0 0 .3 1]);
    tracker.AOIs('left') = left;
    seconds = [0; .03];
    x = [.375; .625];
    y = [.5; .5];
    tracker.StartReplay(table(seconds, x, y), GetSecs - 1);
    right = teAOI([.7 0 1 1]);
    tracker.AOIs('right') = right;
    tracker.Update()
    verifyTrue(testCase, tracker.Finished)
    verifyEqual(testCase, tracker.Buffer(:, 2), [.25; .75])
    verifyEqual(testCase, left.Buffer.InAOI, [1; 0])
    verifyEqual(testCase, right.Buffer.InAOI, [0; 1])
    verifyEqual(testCase, left.Buffer.Time, right.Buffer.Time)
end

function testRecordedGaze(testCase)
% Retain unequal left and right measurements. Rebase only the clocks.

    tracker = teEyeTracker_replay(120);
    seconds = [0; .025];
    gaze = teConvertGaze([.1 .3; .6 .2], seconds, 'xyt', 'taskengine2');
    gaze(:, 5) = [2.7; 3.1];
    gaze(1, 17:19) = [nan nan 0];
    gaze(:, 32:33) = [100 200; 25100 25200];
    trace = table(seconds, gaze);
    tracker.StartReplay(trace, GetSecs - 1);
    tracker.Update()
    saved = tracker.Data;
    verifyEqual(testCase, saved.TrackerType, 'replay')
    verifyEqual(testCase, saved.SampleRate, 120)
    verifyEqual(testCase, saved.Buffer(:, 2:31), gaze(:, 2:31))
    verifyEqual(testCase, saved.Buffer(:, 32:33), repmat(saved.Buffer(:, 1), 1, 2))
    verifyEqual(testCase, trace.gaze, gaze)
end

function testSequentialTraces(testCase)
% A trial may start another trace without overwriting earlier gaze.

    tracker = teEyeTracker_replay;
    seconds = [0; .1];
    x = [0; 1];
    y = [.5; .5];
    trace = table(seconds, x, y);
    start = tracker.StartReplay(trace, GetSecs - 2);
    verifyError(testCase, @() tracker.StartReplay(trace), 'teEyeTracker_replay:Pending')
    tracker.Update()
    verifyError(testCase, @() tracker.StartReplay(trace, start), 'teEyeTracker_replay:Overlap')
    trace.gaze = nan(2, 33);
    verifyError(testCase, @() tracker.StartReplay(trace), 'teEyeTracker_replay:Columns')
    tracker.StartReplay(trace(:, 1:3), start + 1);
    tracker.Update()
    verifyEqual(testCase, tracker.Buffer(:, 2), [x; x])
    verifyEqual(testCase, [tracker.Notepad.Replay.Samples], [2 2])
end
