function tests = test_teSequence
% Check slot indexing, event boundaries and VSSR phase without opening PTB.
    tests = functiontests(localfunctions);
end

function testOrdered(testCase)
    sequence = teSequence(uint8([4;2;4;8]));
    verifyFalse(testCase,sequence.PhaseLocked)
    verifyEqual(testCase,sequence.Frames,[4 2 4 8])
    verifyEqual(testCase,sequence.Epoch,1:4)
    sequence.SendEvent(2,10,'eeg')
    sequence.SendRegisteredEvent(2,"TEST")
    events = sequence.Events{2};
    verifyEqual(testCase,events{1}.event,10)
    verifyEqual(testCase,events{1}.type,'eeg')
    verifyTrue(testCase,events{2}.registered)
    verifyEqual(testCase,events{2}.event,'TEST')
    verifyEmpty(testCase,sequence.Events{3})
end

function testPhase(testCase)
    for hz = [6 10 15]
        [sequence,edges] = teFlickerSequence(1,2,3,hz,5,100,.015);
        verifyTrue(testCase,sequence.PhaseLocked)
        verifyEqual(testCase,numel(sequence.Frames),501)
        verifyEqual(testCase,numel(edges),10*hz+1)
        error = (edges-1)/100 - (0:10*hz)/(2*hz);
        verifyLessThanOrEqual(testCase,max(abs(error)),.005)
        verifyEqual(testCase,sequence.Epoch(edges),edges)
        verifyEqual(testCase,sequence.Frames(edges(1:2:end-1)),3*ones(1,5*hz))
        verifyEqual(testCase,nnz(sequence.Frames==3),10*hz)
        verifyEqual(testCase,sequence.Frames(end),1)
    end
end

function testAmbiguousMarkers(testCase)
    sequence = teSequence([1 1 2 2],'phase',[1 3]);
    verifyError(testCase,@() sequence.SendEvent(2,10),'teSequence:Epoch')
    verifyError(testCase,@() teFlickerSequence(1,2,3,15,5,100,.04),'teSequence:Patch')
    verifyError(testCase,@() teFlickerSequence(1,2,3,6,.1,100,.01),'teSequence:Cycles')
end
