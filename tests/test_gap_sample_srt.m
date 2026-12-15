function tests = test_gap_sample_srt
% Check the external GAP task's sample-based SRT with real TE AOI buffers.
% Put the updated gap task folder on the path before running these tests.

    tests = functiontests(localfunctions);
end

function setupOnce(testCase)
    assumeTrue(testCase, ~isempty(which('gap_sample_srt')), ...
        'The external GAP task is not on the path.')
end

function testFirstDwellAcrossPolls(testCase)
% The first look ends before the second poll. The last look also qualifies.
    area = teAOI([.6 .2 1 .8], .024);
    time = area.Onset + (0:12)' / 120;
    gaze = samples(time);
    gaze(1:2,[2 17]) = .1;
    gaze(7,[4 19]) = 0;
    area.ReceiveGaze(gaze(1:4,:))
    area.ReceiveGaze(gaze(5:end,:))
    [srt, entry] = gap_sample_srt(area, time(2), time(end));
    verifyEqual(testCase, entry, time(3))
    verifyEqual(testCase, srt, time(3) - time(2))
end

function testActivationValidityAndCutoff(testCase)
% A valid eye outside and an invalid eye inside do not count together.
    area = teAOI([.6 .2 1 .8], .024);
    time = area.Onset + (-5:6)' / 120;
    gaze = samples(time);
    gaze(8,4) = 0;
    gaze(8,17) = .1;
    gaze(9:end,4) = 0;
    area.ReceiveGaze(gaze)
    [srt, entry] = gap_sample_srt(area, time(7), time(11));
    verifyTrue(testCase, isnan(entry) && isnan(srt))
    [srt, entry] = gap_sample_srt(area, time(7), time(12));
    verifyEqual(testCase, entry, time(9))
    verifyEqual(testCase, srt, time(9) - time(7))
end

function testMissingAndAnticipatoryTimes(testCase)
    area = teAOI([.6 .2 1 .8], .024);
    time = area.Onset + (0:4)' / 120;
    [srt, entry] = gap_sample_srt(area, time(1), time(end));
    verifyTrue(testCase, isnan(entry) && isnan(srt))
    area.ReceiveGaze(samples(time))
    [srt, entry] = gap_sample_srt(area, NaN, time(end));
    verifyTrue(testCase, isnan(srt))
    verifyEqual(testCase, entry, time(1))
    verifyEqual(testCase, gap_sample_srt(area, time(2), time(end)), time(1) - time(2))
end

function gaze = samples(time)
    gaze = teConvertGaze(repmat([.8 .5], numel(time), 1), time, 'xyt', 'taskengine2');
end
