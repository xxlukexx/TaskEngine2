function startTaskEngine(buildFolder, toolsFolder, nativeFolder)
% Use the checkout and its native dependencies in this MATLAB session.
% Start from a fresh Apple silicon MATLAB desktop in the checkout root.

    assert(strcmp(computer, 'MACA64'), 'Start native Apple silicon MATLAB.')
    repo = fileparts(mfilename('fullpath'));

    % Keep machine paths separate from the TE code and from the saved MATLAB path.
    if nargin < 1
        buildFolder = fullfile(fileparts(repo), 'ptb-native');
    end
    if nargin < 2
        toolsFolder = fullfile(getenv('HOME'), 'code', 'Dev', 'lm_tools');
    end

    % Resolve the build link once so that the checks below identify the exact build.
    buildFolder = char(java.io.File(buildFolder).getCanonicalPath());
    ptb = fullfile(buildFolder, 'Psychtoolbox');
    lsl = fullfile(buildFolder, 'lsl');
    basic = fullfile(ptb, 'PsychBasic');

    assert(isfile(fullfile(repo, 'assets', 'hamster.jpg')), ...
        'Install the TE assets folder in %s before starting.', repo)
    assert(isfile(fullfile(toolsFolder, 'isAbsPath.m')), ...
        'Supply the lm_tools folder as the second input.')
    assert(isfile(fullfile(lsl, 'bin', ['lsl_loadlib_.' mexext])), ...
        'Missing native LSL bindings under %s.', lsl)
    assert(isfile(fullfile(basic, ['Screen.' mexext])), ...
        'Missing the native Screen module under %s.', basic)

    % The current folder can override even the first entry on the search path.
    % Stop if MATLAB resolves any of these names to a different installation.
    addpath(genpath(ptb), '-begin')
    addpath(lsl, fullfile(lsl, 'bin'), toolsFolder, '-begin')
    addpath(repo, fullfile(repo, 'event_relays'), '-begin')

    % Loading the optional clock does not start a display link.
    timingFolder = fullfile(buildFolder, 'te-timing');
    if nargin >= 3 && ~isempty(nativeFolder)
        timingFolder = char(java.io.File(nativeFolder).getCanonicalPath());
        assert(isfile(fullfile(timingFolder, 'teMetalHost')), 'Build the Metal host first.')
        addpath(timingFolder,'-begin')
        checkLocation('teMetal', timingFolder, mexext)
        checkLocation('teMacRefresh', timingFolder, mexext)
    elseif isfile(fullfile(timingFolder, ['teMacRefresh.' mexext]))
        addpath(timingFolder, '-begin')
        checkLocation('teMacRefresh', timingFolder, mexext)
    end

    checkLocation('tePresenter', repo, 'm')
    checkLocation('teFrameTiming', repo, 'm')
    checkLocation('PsychStartup', fullfile(ptb, 'PsychInitialize'), 'm')
    checkLocation('lsl_loadlib', lsl, 'm')
    checkLocation('lsl_loadlib_', fullfile(lsl, 'bin'), mexext)
    checkLocation('isAbsPath', toolsFolder, 'm')
    modules = {'Screen', 'GetSecs', 'WaitSecs', 'PsychHID', 'PsychPortAudio', ...
        'PsychVulkanCore', 'moglcore'};
    for m = 1:numel(modules)
        checkLocation(modules{m}, basic, mexext)
    end

    PsychStartup
    screenVersion = Screen('Version');
    fprintf('Task Engine checkout    %s\n', repo)
    fprintf('Psychtoolbox %s (%s)    %s\n', screenVersion.version, ...
        screenVersion.architecture, ptb)
    fprintf('Lab Streaming Layer    %s\n', lsl)

end

function checkLocation(name, folder, extension)
% A path conflict here can silently mix several versions during a study.

    expected = fullfile(folder, [name '.' extension]);
    actual = which(name);
    assert(strcmp(actual, expected), ...
        'Expected %s but found "%s". Restart MATLAB in the development folder.', ...
        expected, actual)

end
