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

function checkHandles(testCase, items)
% Inspect the private bookkeeping without adding a public diagnostic property.

    previous = warning('off', 'MATLAB:structOnObject');
    restore = onCleanup(@() warning(previous));
    state = struct(items);
    verifyNumElements(testCase, state.prChildPropsH, 2)
    verifyTrue(testCase, all(cellfun(@isvalid, state.prChildPropsH)))
end
