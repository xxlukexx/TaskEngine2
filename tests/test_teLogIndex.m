function tests = test_teLogIndex
%TEST_TELOGINDEX Cache integration without changing legacy log behaviour.
tests = functiontests(localfunctions);
end

function setupOnce(~)
repoRoot = fileparts(fileparts(mfilename('fullpath')));
addpath(repoRoot)
lmTools = fullfile(fileparts(repoRoot), 'lm_tools');
if isfolder(lmTools), addpath(genpath(lmTools)), end
end

function testExtractFromIndexEqualsLegacyExtraction(testCase)
logArray = localLogArray;
legacy = teLogExtract(logArray);
index = teLogIndex(logArray, localEntries);

verifyEqual(testCase, teLogExtract(index), legacy)
verifyEqual(testCase, teLogExtract(index, 'source', 'value'), ...
    legacy(:, {'source', 'value'}))
end

function testLegacyCellAndTableFiltersRemainEquivalent(testCase)
logArray = localLogArray;
fullTable = teLogExtract(logArray);
index = teLogIndex(logArray, localEntries);

[legacyCell, legacyCellMask, legacyCellArray] = ...
    teLogFilter(logArray, 'source', 'alpha');
[cached, cachedMask, cachedArray] = ...
    teLogFilter(index, 'source', 'alpha');
[legacyTable, legacyTableMask] = ...
    teLogFilter(fullTable, 'source', 'alpha');

verifyEqual(testCase, cached, legacyTable)
verifyEqual(testCase, cachedMask, legacyTableMask)
verifyEqual(testCase, cachedArray, legacyCellArray)
verifyEqual(testCase, legacyCell.source, {'alpha'; 'alpha'})
verifyEqual(testCase, legacyCellMask, [true; false; true])
verifyEqual(testCase, legacyCell.logIdx, [1; 3])
end

function testClosedRangeReturnsRowsAndEntryMetadata(testCase)
index = teLogIndex(localLogArray, localEntries);
[tab, rowMask, ~, matches] = ...
    teLogFilter(index, 'IndexRange', [10 20]);

verifyEqual(testCase, rowMask, [false; true; true])
verifyEqual(testCase, tab.source, {'beta'; 'alpha'})
verifyEqual(testCase, matches.LogRow, [2; 2; 3])
verifyEqual(testCase, matches.Value, [10; 20; 20])
verifyEqual(testCase, matches.Label, ["onset"; "offset"; "time"])
end

function logArray = localLogArray
logArray = {
    struct('source', 'alpha', 'value', 1, 'flag', true)
    struct('source', 'beta', 'value', 2, 'flag', false)
    struct('source', 'alpha', 'value', 3, 'flag', true)
    };
end

function entries = localEntries
entries = table([1; 2; 2; 3], [5; 10; 20; 20], ...
    ["early"; "onset"; "offset"; "time"], ...
    'VariableNames', {'LogRow', 'Value', 'Label'});
end
