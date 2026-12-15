function result = manual_flicker_comparison(tasks, materials, folder)
% Repeat the 15 Hz task with fresh windows. Use the original animation
% table in every mode to compare the same measure with logging off and on.
% Clock and stimulus timing can change between launches on a single panel.

    assert(~isfolder(folder))
    mkdir(folder)
    mode = ["reference";"monitor";"monitor";"reference"; ...
        "scheduled";"delayed";"scheduled";"reference";"monitor"];
    result = table(mode,'VariableNames',{'Mode'});
    for k = 1:numel(mode)
        progress = fopen(fullfile(folder,'progress.log'),'a','n','UTF-8');
        fprintf(progress,'Trial %d/%d %s\n',k,numel(mode),mode(k));
        fclose(progress);
        run = fullfile(folder,sprintf('run_%02d',k));
        manual_timing_tasks(tasks,materials,run,mode(k),1)
        data = load(fullfile(run,'frames.mat'),'frames');
        f = data.frames;
        assert(nnz(f.FirstInBlock)==1 && f.BufferedStimuli(1)==0 && ...
            f.BufferedStimuli(end)==0 && all(ismember(f.BufferedStimuli,[0,1])))
        onset = find(diff(f.BufferedStimuli)==1)+1;
        periods = diff(f.VBLSecs(onset));
        assert(~isempty(periods) && all(periods>0))
        result.Calls(k) = height(f);
        result.Cycles(k) = numel(periods);
        result.CycleHz(k) = 1 / mean(periods);
        result.LongestMs(k) = max(periods) * 1000;
        result.Transitions(k) = nnz(diff(f.BufferedStimuli));
        result.Late(k) = nan;
        result.Suppressed(k) = nan;
        if mode(k) ~= "reference"
            file = fullfile(run,'timing.mat');
            [trial,cycles] = review_vis_ss(file);
            assert(isscalar(trial.CycleHz) && abs(trial.CycleHz-result.CycleHz(k))<1e-8)
            writetable(cycles,fullfile(run,'cycles.csv'))
            [~,frames,~,q] = teReviewTiming(file);
            if q.targets
                result.Late(k) = nnz(frames.LateIntervals>0);
                result.Suppressed(k) = q.budgetSkipped;
            end
            if mode(k) == "delayed"
                row = find(frames.Scheduled,1) + 18;
                disp(frames(row-1:row+1,{'TargetIndex','ErrorMs','SubmitMarginMs','BudgetSkipped'}))
                assert(frames.SubmitMarginMs(row)<0 && frames.LateIntervals(row)>0)
            end
        end
    end
    writetable(result,fullfile(folder,'flicker.csv'))
    disp(result)
end
