function software = teSessionSoftware(pres)
% Capture the engine and loaded runtime at session start. Task files are
% added when each list runs because a battery can register tasks later.
    software.engineVersion = sprintf('%.1f-%s', pres.CONST_VERSION_NO, pres.CONST_VERSION_STR);
    % Never attribute pre-resume trials to the current installation.
    software.resumed = pres.Tracker.Resuming;
    software.previous = [];
    if software.resumed, software.previous = pres.Tracker.Software; end
    software.matlab = version;
    software.platform = computer;
    software.backend = 'PTB';
    if pres.MetalActive
        software.backend = 'Metal';
        software.metalAsync = pres.MetalAsync;
    end
    root = fileparts(which('tePresenter'));
    software.engine = teSourceVersion(root);
    software.relays = teSourceVersion(fullfile(root, 'event_relays'));
    modules = {'Screen', 'PsychPortAudio', 'teMacRefresh'};
    if pres.MetalActive
        modules{end+1} = 'teMetal';
    end
    software.modules = struct;
    for k = 1:numel(modules)
        path = which(modules{k});
        if isempty(path), continue, end
        [folder, name, ext] = fileparts(path);
        files = {[name ext]};
        if strcmp(name, 'teMetal')
            files = {[name ext], 'teMetalHost'};
        end
        software.modules.(name) = teSourceVersion(folder, files);
    end
    software.tasks = struct('name',{},'version',{},'source',{},'target',{}, ...
        'resolvedFile',{},'entryPoint',{},'firstTrialGUID',{},'trialGUIDs',{},'shared',{});
end
