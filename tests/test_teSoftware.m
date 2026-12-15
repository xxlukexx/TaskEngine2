function tests = test_teSoftware
% Check fingerprints and sustained cadence warnings without a display.
    tests = functiontests(localfunctions);
end

function testHashes(testCase)
    folder = tempname;
    mkdir(folder)
    cleanup = onCleanup(@() rmdir(folder,'s'));
    file = fullfile(folder,'task.m');
    fid = fopen(file,'wb');
    fwrite(fid,'abc');
    fclose(fid);
    first = teSourceVersion(folder);
    verifyEqual(testCase,first.sha256, ...
        {'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'})
    fclose(fopen(file,'wb'));
    second = teSourceVersion(folder);
    verifyEqual(testCase,second.sha256, ...
        {'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'})
end

function testHalfRate(testCase)
    dt = .020*ones(10,1);
    verifyEqual(testCase,teHalfRateRun(dt,true(10,1),.010),10)
    verifyEqual(testCase,teHalfRateRun(dt,(1:10)~=6,.010),5)
    verifyEqual(testCase,teHalfRateRun(dt,true(10,1),.020),0)
    verifyEqual(testCase,teHalfRateRun([],[],.010),0)
    [half,slow] = teHalfRateRun([dt;.03;.02],true(12,1),.010);
    verifyEqual(testCase,[half slow],[10 12])
end
