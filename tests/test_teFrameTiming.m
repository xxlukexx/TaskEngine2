function tests = test_teFrameTiming
% Check alignment using a known wait on the first frame of two blocks.

    tests = functiontests(localfunctions);

end

function testPreviewWaitAndPause(testCase)

    t = table;
    t.EntrySecs = [1; 1.020; 10; 10.010];
    t.DrawStartSecs = t.EntrySecs;
    t.CompositeStartSecs = t.EntrySecs + .001;
    t.SubmitSecs = t.EntrySecs + .003;
    t.SubmittedSecs = t.SubmitSecs + .0002;
    t.PreviewStartSecs = t.SubmittedSecs;
    t.PreviewCompositeSecs = t.PreviewStartSecs + .001;
    t.PreviewSubmitSecs = t.PreviewCompositeSecs + .001;
    t.PreviewSubmittedSecs = t.PreviewSubmitSecs + .0001;
    t.MainWaitSecs = t.PreviewSubmittedSecs;
    t.StimSecs = t.EntrySecs + .008;
    t.MainReturnedSecs = t.StimSecs;
    t.PreviewWaitSecs = t.MainReturnedSecs;
    t.PreviewReturnedSecs = t.PreviewWaitSecs + [.011; .001; nan; nan];
    t.FinishedSecs = t.StimSecs + [.0115; .0015; .001; .001];
    t.FrameTime = [nan; 20; nan; 10];
    t.FirstInBlock = [1; 0; 1; 0];

    out = teFrameTiming(t, 100);
    verifyEqual(testCase, out.EstimatedSkipped, [nan; 1; nan; 0])
    verifyEqual(testCase, out.PreviousPreviewWaitMs(2), 11, 'AbsTol', 1e-8)
    verifyTrue(testCase, all(isnan(out.PreviousPreviewWaitMs([1 3 4]))))
    verifyTrue(testCase, isnan(out.BetweenCallsMs(3)))
    verifyEqual(testCase, out.MainCompositeMs, 2 * ones(4, 1), 'AbsTol', 1e-8)
    verifyEqual(testCase, out.SubmitAfterStimMs(2), 15, 'AbsTol', 1e-8)

end
