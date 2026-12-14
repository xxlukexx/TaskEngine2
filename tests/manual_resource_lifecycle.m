function manual_resource_lifecycle(previewMode)
% Check recovery from a failed setup and repeated opens on the 14.2-inch Mac.
% Start a fresh R2026a desktop and run startTaskEngineDev first.

    if nargin < 1, previewMode = 'composite'; end
    assert(isequal(Screen('Screens'), 0) && isempty(Screen('Windows')))
    prefs = {'ConserveVRAM', 'VisualDebugLevel', 'Verbosity', ...
        'SkipSyncTests', 'TextRenderer'};
    original = readPreferences(prefs);
    initialPriority = Priority;
    cleanup = onCleanup(@() restoreDesktop(prefs, original, initialPriority));
    Screen('Preference', 'TextRenderer', 0);
    Screen('Preference', 'VisualDebugLevel', 3);
    Screen('Preference', 'SkipSyncTests', 1);
    expected = readPreferences(prefs);

    resolution = Screen('Resolution', 0);
    pres = teResourceProbe;
    pres.PreviewDrawMode = previewMode;
    keyboard = pres.ActiveKeyboard;
    pres.SkipSyncTests = true;
    pres.SkipSyncTests = false;
    pres.SilentMode = true;
    pres.SetMonitorDiagonal(14.2, resolution.width, resolution.height, 'inches')
    try
        pres.OpenWindow
        error('Expected a setup failure.')
    catch err
        if ~strcmp(err.identifier, 'teResourceProbe:Open'), rethrow(err), end
    end
    assert(~pres.WindowOpen && isempty(Screen('Windows')))
    assert(Priority == initialPriority)
    assert(Screen('Preference', 'ConserveVRAM') == expected(1))
    disp('CHECK failed setup recovered')

    % Keep another window open so PTB cannot hide leaks by closing its
    % last graphics context. TE must leave this unrelated window alone.
    sentinel = Screen('OpenWindow', 0, 0, [20 20 150 150]);

    % Recreate the extra image, movie and sound, leaving the other image
    % unprepared. The total number of PTB handles must stay constant.
    pres.OpenWindow
    pres.PrepareStim('et_image_00001')
    pres.PrepareStim('et_video')
    pres.PrepareStim('snd_att_get_00001.wav')
    movie = pres.Stim('et_video');
    sound = pres.Stim('snd_att_get_00001.wav');
    image = pres.Stim('et_image_00001');
    other = pres.Stim('et_image_00002');
    count = numel(Screen('Windows'));
    pres.CloseDrawPane
    assert(numel(Screen('Windows')) == count - 1)
    pres.OpenDrawPane
    for cycle = 1:3
        if cycle == 2
            pres.ReopenDrawPane
        elseif cycle == 3
            pres.CloseWindow
            assert(~movie.Prepared && ~sound.Prepared)
            assert(~image.Prepared && isnan(image.TexturePtr))
            assert(isequal(Screen('Windows'), sentinel) && Priority == initialPriority)
            pres.OpenWindow
        end
        assert(movie.Prepared && sound.Prepared)
        assert(image.Prepared && ~other.Prepared)
        assert(ismember(image.TexturePtr, Screen('Windows')))
        pres.DrawStim('et_image_00001', [2 3 8 9])
        pres.RefreshDisplay;
        fprintf('CYCLE %d with %d handles\n', cycle, numel(Screen('Windows')))
        assert(numel(Screen('Windows')) == count)
    end
    pres.Shutdown
    assert(isequal(Screen('Windows'), sentinel) && Priority == initialPriority)
    Screen('Close', sentinel)
    assert(isempty(Screen('Windows')))
    assert(isequal(readPreferences(prefs), expected))
    assert(~KbQueueReserve(3, 2, keyboard))
    disp('CHECK shutdown restored preferences, priority and keyboard')
end

function values = readPreferences(prefs)
    values = cellfun(@(name) Screen('Preference', name), prefs);
end

function restoreDesktop(prefs, original, initialPriority)
    Priority(initialPriority)
    Screen('CloseAll')
    for k = 1:numel(prefs)
        Screen('Preference', prefs{k}, original(k));
    end
end
