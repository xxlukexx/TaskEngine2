function summary = check_session_software(folder)
% Reopen one synthetic session. Check row versions and provenance without
% depending on the original files or the MATLAB path used during recording.
    file = dir(fullfile(folder,'**','tracker_*.mat'));
    assert(isscalar(file),'Expected one tracker.')
    saved = load(fullfile(file.folder,file.name),'tracker');
    tracker = saved.tracker;
    if isa(tracker,'uint8'), tracker = getArrayFromByteStream(tracker); end
    software = tracker.Software;
    assert(~isempty(software) && ~isempty(software.engine.sha256))
    if strcmp(software.backend,'Metal')
        assert(numel(software.modules.teMetal.sha256)==2)
    end
    log = tracker.Log;
    rows = log(cellfun(@(x) strcmp(x.topic,'trial_log_data'),log));
    guid = cellfun(@(x) string(x.trialguid),rows(:));
    assert(~isempty(guid))
    matches = zeros(numel(rows),1);
    tasks = software.tasks;
    summary = table(string({tasks.name})',string({tasks.target})', ...
        'VariableNames',{'Task','Target'});
    summary.Version = strings(height(summary),1);
    summary.Rows = zeros(height(summary),1);
    summary.EntrySHA256 = strings(height(summary),1);
    for k = 1:numel(tasks)
        task = tasks(k);
        assert(isscalar(task.entryPoint.sha256) && numel(task.entryPoint.sha256{1})==64)
        summary.EntrySHA256(k) = task.entryPoint.sha256{1};
        if ~isempty(task.version), summary.Version(k) = string(task.version); end
        if isfield(task,'trialGUIDs')
            selected = ismember(guid,string(task.trialGUIDs));
        else
            % Early alpha stored just the first GUID of each task registration.
            selected = guid==string(task.firstTrialGUID);
        end
        summary.Rows(k) = nnz(selected);
        matches = matches + selected;
        assert(all(cellfun(@(r) isequal(r.taskversion,task.version),rows(selected))))
    end
    if isfield(tasks,'trialGUIDs'), assert(all(matches==1)), end
    fprintf('%s %s, %d registrations, %d/%d rows matched.\n', ...
        software.engineVersion,software.backend,numel(tasks),nnz(matches==1),numel(rows))
    writetable(summary,fullfile(folder,'software.csv'))
end
