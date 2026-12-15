function comparison = compare_master_sessions(reference, candidate)
% Compare only successful presentations of the same fixture. Keep failed
% or absent baseline tasks visible and never score them as equivalent.
    old = readBattery(reference);
    new = readBattery(candidate);
    comparison = new.report(:,{'Task','Status','Rows','Events','MedianMs'});
    n = height(comparison);
    comparison.Previous = strings(n,1);
    comparison.PreviousMedianMs = nan(n,1);
    comparison.Checked = false(n,1);
    comparison.SameEvents = false(n,1);
    comparison.SameFields = false(n,1);
    comparison.Changed = strings(n,1);
    for k = 1:n
        task = comparison.Task(k);
        before = find(old.report.Task==task);
        if isempty(before), continue, end
        assert(isscalar(before),'Use compare_timing_sessions for repeated blocks.')
        comparison.Previous(k) = old.report.Status(before);
        comparison.PreviousMedianMs(k) = old.report.MedianMs(before);
        if ~ismember(comparison.Previous(k),["recorded","review"]) || ...
                ~ismember(comparison.Status(k),["recorded","review"])
            continue
        end
        [a,original] = readBlock(old,before);
        [b,current] = readBlock(new,k);
        comparison.Checked(k) = true;
        comparison.SameEvents(k) = isequaln(original,current);
        if numel(a)~=numel(b), continue, end
        changed = cell(numel(a),1);
        same = true;
        for j = 1:numel(a)
            names = union(fieldnames(a{j}),fieldnames(b{j}));
            different = false(size(names));
            for m = 1:numel(names)
                key = names{m};
                if ~isfield(a{j},key) || ~isfield(b{j},key) || ...
                        ~strcmp(class(a{j}.(key)),class(b{j}.(key)))
                    same = false;
                    different(m) = true;
                elseif ~isequaln(a{j}.(key),b{j}.(key))
                    different(m) = true;
                end
            end
            changed{j} = string(names(different));
        end
        comparison.SameFields(k) = same;
        comparison.Changed(k) = strjoin(unique(vertcat(changed{:})),',');
    end
    writetable(comparison,fullfile(candidate,'comparison.csv'))
end

function data = readBattery(folder)
% One master rehearsal per folder, with explicit log bounds for every block.
    data.folder = folder;
    data.report = readtable(fullfile(folder,'report.csv'),'TextType','string');
    file = dir(fullfile(folder,'**','tracker_*.mat'));
    assert(isscalar(file))
    saved = load(fullfile(file.folder,file.name),'tracker');
    data.log = saved.tracker.Log;
end

function [trials,events] = readBlock(data,k)
% Compare marker payload and trial membership separately from timestamps.
    info = load(fullfile(data.folder,data.report.Folder(k),'operator.mat'),'logRange');
    rows = data.log(info.logRange(1):info.logRange(2));
    topics = cellfun(@(r) string(r.topic),rows);
    trials = rows(topics=="trial_log_data");
    ids = cellfun(@(r) string(r.trialguid),trials);
    markers = rows(topics=="event");
    events = cell(numel(markers),2);
    for j = 1:numel(markers)
        events{j,1} = markers{j}.data;
        events{j,2} = find(ids==string(markers{j}.trialguid),1);
    end
end
