function tests = test_teDiagnostics
% Check that invalid requests describe the failure and preserve existing data.

    tests = functiontests(localfunctions);

end

function testUnknownLayerField(testCase)

    layers = teLayers;
    layers('testLayer').ptr = 10;
    before = layers.Items;
    try
        value = layers('testLayer').missingField; %#ok<NASGU>
        error('Reading an unknown field should fail.')
    catch err
        verifyEqual(testCase, err.message, 'No field missingField exists in layer testLayer.')
    end
    verifyEqual(testCase, layers.Items, before)

end

function testInvalidWriteLeavesLayerListUnchanged(testCase)

    layers = teLayers;
    layers('testLayer').ptr = 10;
    try
        layers('newLayer').missingField = 20;
        error('Writing an unknown field should fail.')
    catch err
        verifyEqual(testCase, err.message, 'No field missingField exists in layer newLayer.')
    end
    verifyEqual(testCase, layers.Names, {'testLayer'})
    verifyEqual(testCase, layers('testLayer').ptr, 10)

end

function testUnknownListVariable(testCase)

    list = teList;
    before = list.Table;
    try
        list.DeleteVariable('missingVariable')
        error('Deleting an unknown variable should fail.')
    catch err
        verifyEqual(testCase, err.message, 'Variable name missingVariable not found.')
    end
    verifyEqual(testCase, list.Table, before)

end

function testMissingTrackerRoot(testCase)

    % teTracker reseeds the generator when it is constructed.
    previousState = rng;
    cleanup = onCleanup(@() rng(previousState));
    root = tempname;
    mkdir(root)
    tracker = teTracker(root);
    rmdir(root)
    verifyFalse(testCase, tracker.Valid)
    verifyEqual(testCase, tracker.ValidationErrors, ...
        sprintf('Root path %s does not exist', root))
    verifyFalse(testCase, isfolder(root))

end
