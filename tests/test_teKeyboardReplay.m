function tests = test_teKeyboardReplay
% Check the PTB queue semantics at fixed times without a window or keypress.

    tests = functiontests(localfunctions);
end

function testRepeatedPressAndSeparateRelease(testCase)
% Keep only the last transition of each kind for each key in a poll.

    seconds = [0; .1; .2; .3; .4];
    role = repmat("participant", 5, 1);
    key = ["f"; "j"; "f"; "f"; "f"];
    down = logical([1; 1; 0; 1; 0]);
    replay = teKeyboardReplay(table(seconds, role, key, down), 100);
    f = KbName('f');
    j = KbName('j');

    [press, release] = replay.Poll('participant', 99);
    verifyFalse(testCase, any(press) || any(release))
    [press, release] = replay.Poll('participant', 100.3);
    verifyEqual(testCase, press([f j]), [100.3 100.1])
    verifyEqual(testCase, release([f j]), [100.2 0])
    [press, release] = replay.Poll('participant', 100.4);
    verifyFalse(testCase, any(press))
    verifyEqual(testCase, release(f), 100.4)
    [press, release] = replay.Poll('participant', 101);
    verifyFalse(testCase, any(press) || any(release))
end

function testRolesAndHeldState(testCase)
% Two roles may share one physical keyboard. Only the active role responds.

    seconds = [0; 0; .5];
    role = ["operator"; "participant"; "participant"];
    key = ["Tab"; "Space"; "Space"];
    down = logical([1; 1; 0]);
    replay = teKeyboardReplay(table(seconds, role, key, down), 100);
    space = KbName('Space');

    held = replay.Held('participant', space, [99 100 100.25 100.5]);
    verifyEqual(testCase, held, logical([0 1 1 0]))
    verifyFalse(testCase, replay.Held('operator', space, 100))
    press = replay.Poll('participant', 100);
    verifyEqual(testCase, press(space), 100)
    verifyEqual(testCase, nnz(press), 1)
    verifyFalse(testCase, any(replay.Poll('operator', 100)))
end

function testFlushWhileHeld(testCase)
% Clearing old transitions leaves held state and future releases intact.

    seconds = [0; 1];
    role = ["operator"; "operator"];
    key = ["Tab"; "Tab"];
    down = logical([1; 0]);
    replay = teKeyboardReplay(table(seconds, role, key, down), 10);
    tab = KbName('Tab');
    replay.Flush(10);
    verifyTrue(testCase, replay.Held('operator', tab, 10.5))
    [press, release] = replay.Poll('operator', 11);
    verifyFalse(testCase, any(press))
    verifyEqual(testCase, release(tab), 11)
end

function testInvalidTrace(testCase)
% Reject ambiguous timelines before starting a session.

    seconds = [1; 0];
    role = ["operator"; "operator"];
    key = ["Tab"; "Tab"];
    down = logical([1; 0]);
    events = table(seconds, role, key, down);
    verifyError(testCase, @() teKeyboardReplay(events, 10), ...
        'MATLAB:expectedNondecreasing')
    verifyError(testCase, @() teKeyboardReplay(events(:, 2:end), 10), ...
        'teKeyboardReplay:Columns')
    events.seconds = [0; 1];
    events.key(2) = "not-a-PTB-key";
    verifyError(testCase, @() teKeyboardReplay(events, 10), ...
        'teKeyboardReplay:Key')
end
