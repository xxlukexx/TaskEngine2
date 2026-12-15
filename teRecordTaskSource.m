function teRecordTaskSource(tracker, task, name, target, trialGUID)
% Save the task version and actual entry point before its first trial.
% A study can call a shared helper outside the task's own folder.
    software = tracker.Software;
    if isempty(software), return, end
    resolved = which(target);
    for k = numel(software.tasks):-1:1
        previous = software.tasks(k);
        if strcmp(previous.name, name) && strcmp(previous.target, target) && ...
                strcmp(previous.source.folder, task.Path) && ...
                strcmp(previous.resolvedFile, resolved) && isequal(previous.version, task.VersionString)
            software.tasks(k).trialGUIDs{end+1} = trialGUID;
            tracker.Software = software;
            return
        end
    end

    record.name = name;
    record.version = task.VersionString;
    record.source = teSourceVersion(task.Path);
    record.target = target;
    record.resolvedFile = resolved;
    record.entryPoint = [];
    record.firstTrialGUID = trialGUID;
    record.trialGUIDs = {trialGUID};
    % Wrappers such as reading can use the shared movie or image task.
    % Record the available implementations separately from the entry point.
    record.shared = struct;
    for helper = {'video_trial','image_trial'}
        path = which(helper{1});
        if ~isfile(path) || strcmp(path,resolved), continue, end
        [folder,file,ext] = fileparts(path);
        record.shared.(file) = teSourceVersion(folder,{[file ext]});
    end
    if isfile(resolved)
        [folder, file, ext] = fileparts(resolved);
        record.entryPoint = teSourceVersion(folder, {[file ext]});
    else
        warning('teTask:Unresolved', 'Cannot fingerprint the entry point %s.', target)
    end
    software.tasks(end+1) = record;
    tracker.Software = software;
end
