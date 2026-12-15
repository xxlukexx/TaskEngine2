function tests = test_teCollectionResources
% Check the child values used by stimulus and task collections as they change.

    tests = functiontests(localfunctions);
end

function testChildHandlesStayBounded(testCase)
    items = teCollection;
    items.ChildProps = {'Width', 'Height'};
    for k = 1:50
        items.AddItem(struct('Width', k, 'Height', k + 1), num2str(k))
    end
    verifyEqual(testCase, items.Width, num2cell(1:50))
    verifyEqual(testCase, items.Height, num2cell(2:51))
    checkHandles(testCase, items)
    items.RemoveItem('1')
    verifyEqual(testCase, items.Width, num2cell(2:50))
    checkHandles(testCase, items)
    items.Clear;
    verifyEmpty(testCase, items.Height)
    checkHandles(testCase, items)
end

function testStimulusIdentity(testCase)
% Only the playing handle should match, including after a change of order.

    items = teCollection('teStim');
    first = teStim;
    second = teStim;
    items.AddItem(first, 'first')
    items.AddItem(second, 'second')
    items.AddItem(first, 'alias')

    verifyEqual(testCase, items.LookupIndex(first), [1 3])
    verifyEqual(testCase, items.LookupIndex(second), 2)
    verifyEmpty(testCase, items.LookupIndex(teStim()))
    items.SortByIndex([2 1 3])
    items.RemoveItem('first')
    verifyEqual(testCase, items.LookupIndex(first), 2)
    verifyEqual(testCase, items.LookupIndex('second'), 1)
    items.Clear();
    verifyEmpty(testCase, items.LookupIndex(first))
end

function testMixedStimulusLookup(testCase)
% An untyped collection may also contain data that cannot use handle equality.

    items = teCollection;
    stim = teStim;
    items.AddItem(struct('name', 'reward'), 'metadata')
    items.AddItem(stim, 'reward')
    verifyEqual(testCase, items.LookupIndex(stim), 2)
end

function checkHandles(testCase, items)
% Inspect the private bookkeeping without adding a public diagnostic property.

    previous = warning('off', 'MATLAB:structOnObject');
    restore = onCleanup(@() warning(previous));
    state = struct(items);
    verifyNumElements(testCase, state.prChildPropsH, 2)
    verifyTrue(testCase, all(cellfun(@isvalid, state.prChildPropsH)))
end
