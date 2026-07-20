function tests = test_teFindFile
tests = functiontests(localfunctions);
end

function testIgnoresAppleDoubleSidecar(testCase)
folder = tempname;
mkdir(folder)
cleanup = onCleanup(@() rmdir(folder, 's')); %#ok<NASGU>
fclose(fopen(fullfile(folder, 'tracker_study_subject.mat'), 'w'));
fclose(fopen(fullfile(folder, '._tracker_study_subject.mat'), 'w'));

found = teFindFile(folder, '*tracker*.mat');

verifyEqual(testCase, string(found), ...
    string(fullfile(folder, 'tracker_study_subject.mat')))
end

function testStillReturnsRealDuplicates(testCase)
folder = tempname;
mkdir(folder)
cleanup = onCleanup(@() rmdir(folder, 's')); %#ok<NASGU>
fclose(fopen(fullfile(folder, 'tracker_one.mat'), 'w'));
fclose(fopen(fullfile(folder, 'tracker_two.mat'), 'w'));

found = teFindFile(folder, 'tracker*.mat');

verifyTrue(testCase, iscell(found))
verifyEqual(testCase, numel(found), 2)
end
