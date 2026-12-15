function plan = master_timing_plan(root, selection)
% Inventory the whole master tree, including empty folders and exclusions.
% New directories stay visible until a representative trial is specified.

    assert(isfolder(root),'The master task tree is unavailable.')
    entries = dir(root);
    dirs = string({entries([entries.isdir]).name})';
    dirs = dirs(~ismember(dirs,[".",".."]));
    assert(~isempty(dirs),'No task folders found.')

    excluded = ["face_ssvep","flickererp","georgia_pci","liveeeg_gan"];
    known = ["antisaccade","aud_ss","audgate","between","breakimg",...
        "consat","dancingladies","emotion","et_hab","faceerp",...
        "fasterp","fleetingfilms","fomo","foodpref","gap",...
        "geopref","image","ms","ms_biomotion","ns_50faces",...
        "ns_cont","ns_dollhouse","ns_pip_local_lang","ns_pip_peppa","oddball",...
        "oddball_pond","ph2_mmn","plr","popout","reading",...
        "resting_pond","resting_sensor","resting_sleep","restingstate","restingvideos2",...
        "rocket","singing","speechpic","static_social","tactgate",...
        "video","vis_ss","vissearch_ox","vissearch2"];
    names = unique([dirs;known';excluded']);
    plan = table(names,'VariableNames',{'Task'});
    plan.Target = names + "_trial";
    plan.Target(names=="audgate") = "audgate2_trial";
    plan.Target(names=="geopref") = "video_trial";
    plan.Target(names=="ph2_mmn") = "ph2_mmn_block";
    plan.Target(names=="oddball") = "oddball_listVideoChoices";
    plan.Target(names=="restingstate") = "";

    plan.Status = repmat("pending",height(plan),1);
    plan.Status(~ismember(names,known)) = "unmapped";
    plan.Status(~ismember(names,dirs)) = "missing";
    plan.Status(ismember(names,excluded)) = "excluded";
    if ismember("restingstate",dirs)
        files = dir(fullfile(root,'restingstate','**','*.m'));
        if isempty(files)
            plan.Status(names=="restingstate") = "no source";
        else
            plan.Status(names=="restingstate") = "unmapped";
        end
    end

    % Keep the requested order, including intentional repetitions. The rest
    % of the inventory stays visible below the battery in the report.
    if nargin > 1 && ~isempty(selection)
        selected = string(selection);
        [found,order] = ismember(selected(:),plan.Task);
        assert(all(found),'TE:UnknownMasterTask','Unknown task selection.')
        other = ~ismember(plan.Task,selected);
        plan.Status(other & plan.Status=="pending") = "not selected";
        plan = [plan(order,:); plan(other,:)];
    end
end
