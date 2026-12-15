function tests = test_master_timing
% Check task coverage and review without a PTB display or shared stimuli.
    tests = functiontests(localfunctions);
end

function testInventory(testCase)
    root = tempname;
    mkdir(root)
    cleanup = onCleanup(@() rmdir(root,'s'));
    for name = ["new_task","geopref","restingstate","oddball","face_ssvep","ph2_mmn"]
        mkdir(fullfile(root,name))
    end
    t = master_timing_plan(root);
    verifyEqual(testCase,numel(unique(t.Task)),height(t))
    verifyEqual(testCase,t.Task(t.Status=="excluded"), ...
        ["face_ssvep";"flickererp";"georgia_pci";"liveeeg_gan"])
    verifyEqual(testCase,t.Status(t.Task=="restingstate"),"no source")
    verifyEqual(testCase,t.Status(t.Task=="new_task"),"unmapped")
    verifyEqual(testCase,t.Status(t.Task=="vis_ss"),"missing")
    verifyEqual(testCase,t.Target(t.Task=="geopref"),"video_trial")
    verifyEqual(testCase,t.Target(t.Task=="oddball"),"oddball_listVideoChoices")
    verifyEqual(testCase,t.Target(t.Task=="ph2_mmn"),"ph2_mmn_block")
    fclose(fopen(fullfile(root,'restingstate','new.m'),'w'));
    t = master_timing_plan(root);
    verifyEqual(testCase,t.Status(t.Task=="restingstate"),"unmapped")
end

function testPartialTiming(testCase)
% Ignore the gap between trials. A 20 ms interval at 100 Hz is long,
% but with no requested deadline the missed count must remain unknown.
    run = tempname;
    mkdir(run)
    cleanup = onCleanup(@() rmdir(run,'s'));
    setup = struct('clockStatus','unavailable','skipSyncTests',1);
    clock = tePresentationClock(100,fullfile(run,'timing.mat'),setup);
    times = [1 1.02 2 2.003 2.013];
    labels = {'a','a','b','b','b'};
    for k = 1:numel(times)
        values = nan(1,29);
        values([5 6 7 13 14 20 21]) = [times(k) times(k) 10+k 0 0 1 0];
        clock.Record('reading',labels{k},values)
    end
    clock.Dispatch('reading','a','READING_EN_OFFSET','log',11,2,2.001)
    clock.Save()
    row = table("reading","failed",'VariableNames',{'Task','Status'});
    [result,~,~,intervals] = review_master_trial(run,row,100);
    verifyEqual(testCase,intervals,[20;3;10],'AbsTol',1e-9)
    verifyEqual(testCase,result.Status,"failed")
    verifyEqual(testCase,[result.Calls result.Long result.Short result.LinkedEvents],[5 1 1 1])
    verifyTrue(testCase,isnan(result.MissedEstimate))

    tracker.Log = {struct('topic','trial_log_data')};
    save(fullfile(run,'tracker_test.mat'),'tracker')
    tabPolls = 1;
    save(fullfile(run,'operator.mat'),'tabPolls')
    row.Status = "pending";
    result = review_master_trial(run,row,100);
    verifyEqual(testCase,result.Status,"review")
    verifyTrue(testCase,contains(result.Note,"READING_EN_ONSET"))
end

function testBatteryOrder(testCase)
% Two icon trials must stay on opposite sides of the intervening movie.
    root = tempname;
    mkdir(root)
    cleanup = onCleanup(@() rmdir(root,'s'));
    for name = ["video","image","vis_ss","flickererp"]
        mkdir(fullfile(root,name))
    end

    sequence = ["vis_ss","video","flickererp","vis_ss"];
    plan = master_timing_plan(root,sequence);
    verifyEqual(testCase,plan.Task(1:4),sequence')
    verifyEqual(testCase,plan.Task(plan.Status=="pending"),["vis_ss";"video";"vis_ss"])
    verifyEqual(testCase,plan.Status(plan.Task=="image"),"not selected")
    verifyEqual(testCase,plan.Status(plan.Task=="flickererp"),"excluded")
    verifyError(testCase,@() master_timing_plan(root,"not_a_task"),'TE:UnknownMasterTask')
end

function testBatteryLogRange(testCase)
% Only count this occurrence's responses, even if a neighbouring trial
% of the same task failed. The live and reloaded reports should agree.
    root = tempname;
    run = fullfile(root,'002','image');
    mkdir(run)
    cleanup = onCleanup(@() rmdir(root,'s'));
    setup = struct('clockStatus','unavailable','skipSyncTests',1);
    clock = tePresentationClock(100,fullfile(run,'timing.mat'),setup);
    for k = 1:3
        values = nan(1,29);
        values([5 6 7 13 14 20 21]) = [k k 10+k 0 0 1 0];
        clock.Record('image','a',values)
    end
    clock.Save()
    tracker.Log = {struct('topic','trial_error'),struct('topic','event','trialguid','a'), ...
        struct('topic','trial_log_data','trialguid','a'),struct('topic','trial_log_data')};
    save(fullfile(root,'tracker_test.mat'),'tracker')
    tabPolls = 2;
    logRange = [2 3];
    save(fullfile(run,'operator.mat'),'tabPolls','logRange')

    row = table("image","pending",'VariableNames',{'Task','Status'});
    live = review_master_trial(run,row,100,tracker.Log(2:3));
    saved = review_master_trial(run,row,100);
    verifyEqual(testCase,saved,live)
    verifyEqual(testCase,[saved.Rows saved.Events saved.TabPolls],[1 1 2])
    verifyEqual(testCase,saved.Status,"recorded")
    tracker.Log{2}.trialguid = 'previous';
    mixed = review_master_trial(run,row,100,tracker.Log(2:3));
    verifyEqual(testCase,mixed.Status,"review")
    verifyTrue(testCase,contains(mixed.Note,"another trial"))
end
