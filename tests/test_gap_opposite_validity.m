function tests = test_gap_opposite_validity
% Check online GAP counts with the external task folder on the path.

    tests = functiontests(localfunctions);
end

function setupOnce(testCase)
    assumeTrue(testCase, ~isempty(which('gap_opposite_validity')), ...
        'The updated GAP task is not on the path.')
end

function testTargetAndOppositeOnBothSides(testCase)
% The same look should pass for one target and fail for its mirror.
    for targetOnLeft = [true false]
        if targetOnLeft
            target = .1;
        else
            target = .9;
        end
        opposite = 1 - target;
        verifyTrue(testCase, score(targetOnLeft, repmat(target, 8, 1)))
        verifyFalse(testCase, score(targetOnLeft, repmat(opposite, 8, 1)))
    end
end

function testThresholdAndEventWindow(testCase)
% Two of eight opposite samples are allowed. Extra looks outside the
% command window must not enter either the numerator or denominator.
    x = [.9; .9; .5; .5; .1; .1; .1; .1];
    [valid, reason] = score(true, x);
    verifyTrue(testCase, valid)
    verifyEqual(testCase, reason, 'valid')
    x(3) = .9;
    [valid, reason] = score(true, x);
    verifyFalse(testCase, valid)
    verifyEqual(testCase, reason, 'Prop looking > .25')
end

function testNoValidSamples(testCase)
    [valid, reason] = score(false, nan(8, 1));
    verifyFalse(testCase, valid)
    verifyEqual(testCase, reason, 'No valid gaze samples')
end

function [valid, reason] = score(targetOnLeft, x)
% Register the historical regions after collecting gaze, as GAP does.
    tracker = teEyeTracker;
    tracker.Valid = true;
    x = [.9; x; .9];
    time = teGetSecs - 1 + (1:numel(x))' / 120;
    gaze = teConvertGaze([x, .5 * ones(size(x))], time, 'xyt', 'taskengine2');
    gaze(isnan(x), [4 19]) = 0;
    tracker.StoreNewGaze(gaze);
    [valid, reason] = gap_opposite_validity(tracker, targetOnLeft, time(2), time(end-1));
end
