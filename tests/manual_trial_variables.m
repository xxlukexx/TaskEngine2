function manual_trial_variables(root, folder)
% Run a short trial-variable comparison on a private GEN2020 staging tree.
% Include the shared foodpref task in root/tasks. The visual search PNGs
% stand in for food stimuli. This checks task logic, not stimulus validity.

    assert(isempty(Screen('Windows')) && isequal(Screen('Screens'), 0))
    assert(~isfolder(folder))
    mkdir(folder)
    originalPath = path;
    restore = onCleanup(@() path(originalPath));
    addpath(fullfile(root, 'tasks', 'image'))
    fprintf('Presenter %s\nTrial entry %s\n', which('tePresenter'), which('teReadyForTrial'))
    fprintf('Task tree %s\n', root)
    runExamples(root, fullfile(folder, 'examples'))
    manual_gen2020_et(root, fullfile(folder, 'gen2020'), true, true)
end

function runExamples(root, folder)
% Keep window limits off for foodpref so no mid-session reopen is needed.
    mkdir(folder)
    pres = teTrialVariableProbe;
    cleanup = onCleanup(@() pres.Shutdown());
    pres.SkipSyncTests = true;
    pres.SilentMode = true;
    pres.StampVideoOnSessionStart = false;
    pres.HandleTrialErrors = false;
    pres.ClearCommandWindowDuringListExecution = false;
    pres.SetMonitorDiagonal(24, 16, 9, 'inches')
    pres.WindowLimitEnabled = false;
    pres.Tasks('foodpref') = teTask(fullfile(root, 'tasks', 'foodpref'));
    assert(strcmp(which('image_trial'), fullfile(root, 'tasks', 'image', 'image_trial.m')))
    pres.Tracker.Path_Root = folder;
    pres.Tracker.AddVariable([], 'Fixture', 'makeSubFolders', true)
    pres.Tracker.Fixture = 'synthetic_trial_variables';

    % Submit the examples through ExecuteList and the normal session writer.
    list = teList;
    trials = repmat(list.Table, 3, 1);
    trials.Task(:) = {'foodpref'};
    trials.Target = {'teVariableTrial'; 'teVariableTrial'; 'foodpref_trial'};
    trials.Key = {'nested'; 'rows'; 'food'};
    trials.MixedInput = repmat({'Keep My Case'}, 3, 1);
    trials.Image = repmat({'food.png'}, 3, 1);
    trials.BlockType = repmat({'experiment'}, 3, 1);
    trials.BlockNo = ones(3,1);
    trials.ProbeSide = ones(3,1);
    list.Table = trials;
    pres.Lists('examples') = list;
    pres.OpenWindow
    checkStandaloneInputs(pres)
    pres.EventRelays('log') = teEventRelay_Log(pres);
    tracker = teEyeTracker_replay(120);
    tracker.FollowAOIs(.22, .45, .02)
    pres.EyeTracker = tracker;
    images = fullfile(root, 'tasks', 'vissearch_ox', 'stimuli');
    pres.LoadStim(fullfile(images, '+1.png'), 'food.png', 'foodpref')
    pres.LoadStim(fullfile(images, '+2.png'), 'probe_left.png', 'foodpref')
    pres.LoadStim(fullfile(images, '+3.png'), 'probe_right.png', 'foodpref')
    pres.StartSession()
    pres.Deadline = GetSecs + 30;
    pres.ExecuteList('examples')
    pres.EndSession()
    assert(isempty(fieldnames(pres.CurrentVariables)))
end

function checkStandaloneInputs(pres)
% Manual calls and ECK adapters still expect lowercase input names.
    input = struct('Type', 'trial', 'MixedInput', 'Keep My Case');
    [~, direct] = teReadyForTrial(pres, input);
    assert(strcmp(direct.mixedinput, input.MixedInput))
    [~, detached] = teReadyForTrial(pres, hstruct(input));
    assert(strcmp(detached.mixedinput, input.MixedInput))

    input.Type = 'eck';
    [~, legacy, values, names] = teReadyForTrial(pres, input);
    assert(isequal(values, struct2cell(legacy)'))
    assert(isequal(names, {'type', 'mixedinput'}))

    % A collision must stop conversion before either value is lost.
    input.mixedinput = 99;
    try
        teReadyForTrial(pres, input)
        error('The duplicate field names should have been rejected.')
    catch err
        assert(strcmp(err.identifier, 'MATLAB:DuplicateFieldName'))
    end
end
