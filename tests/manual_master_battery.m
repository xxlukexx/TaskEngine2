function report = manual_master_battery(root,folder,hz,tasks,screen,displayID,strict)
% Run the requested task sequence in one TE session. Repeat a name to
% measure the same task at different points in the battery. An empty
% selection runs all mapped entries in master_timing_plan.

    if nargin < 4, tasks = []; end
    if nargin < 5, screen = 0; end
    if nargin < 6, displayID = []; end
    if nargin < 7, strict = screen ~= 0; end

    report = manual_master_timing(root,folder,hz,tasks,screen,displayID,strict,'battery');
end
