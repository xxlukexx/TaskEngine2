function result = compare_timing_sessions(reference, candidate)
% Compare reopened synthetic sessions in trial order. Report every field
% difference, including fresh times, IDs and variable-length measurements.
% No implicit exclusions or comparisons by participant name.

    old = readSession(reference);
    new = readSession(candidate);
    assert(isequal(old.targets,new.targets), 'Trial targets or trial order changed.')
    assert(isequal(old.owner,new.owner), 'Trial GUID relationships changed.')
    n = numel(new.rows);
    added = strings(n,1);
    removed = strings(n,1);
    retyped = strings(n,1);
    different = strings(n,1);
    eventMatch = false(n,1);
    for k = 1:n
        before = old.rows{k};
        after = new.rows{k};
        a = fieldnames(before);
        b = fieldnames(after);
        added(k) = strjoin(setdiff(b,a),',');
        removed(k) = strjoin(setdiff(a,b),',');
        names = intersect(a,b);
        sameClass = cellfun(@(x) strcmp(class(before.(x)),class(after.(x))),names);
        equal = cellfun(@(x) isequaln(before.(x),after.(x)),names);
        retyped(k) = strjoin(names(~sameClass),',');
        different(k) = strjoin(names(~equal),',');
        eventMatch(k) = isequaln(old.payload(old.trial == old.owner(k)), ...
            new.payload(new.trial == new.owner(k)));
    end
    result.rows = table(new.targets,added,removed,retyped,different,eventMatch, ...
        'VariableNames',{'Target','Added','Removed','Retyped','Changed','EventsMatch'});
    result.eventOrder = isequaln(old.payload,new.payload) && isequal(old.trial,new.trial);
    result.events = [numel(old.payload),numel(new.payload)];
    result.schema = all(added == "" & removed == "" & retyped == "");
    fprintf('%d trial rows, schema match %d, %d vs %d events, order and ownership match %d\n', ...
        n,result.schema,result.events,result.eventOrder)
    writetable(result.rows,fullfile(candidate,'comparison.csv'))
end

function data = readSession(folder)
% Map each new GUID to its first trial ordinal. Retain unowned events as zero.
    file = dir(fullfile(folder,'**','tracker_*.mat'));
    assert(isscalar(file),'Expected one saved tracker file.')
    saved = load(fullfile(file.folder,file.name),'tracker');
    log = saved.tracker.Log;
    topics = cellfun(@(x) string(x.topic),log);
    assert(~any(topics == "trial_error"))
    data.rows = log(topics == "trial_log_data");
    assert(~isempty(data.rows))
    data.targets = cellfun(@(x) string(x.target),data.rows(:));
    ids = cellfun(@(x) string(x.trialguid),data.rows(:));
    [~,data.owner] = ismember(ids,ids);
    markers = log(topics == "event");
    data.payload = cellfun(@(x) x.data,markers(:),'UniformOutput',false);
    data.trial = zeros(numel(markers),1);
    for k = 1:numel(markers)
        if ~isempty(markers{k}.trialguid)
            idx = find(ids == string(markers{k}.trialguid),1);
            assert(~isempty(idx),'Unmatched event owner.')
            data.trial(k) = idx;
        end
    end
end
