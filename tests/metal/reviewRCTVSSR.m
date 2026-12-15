function trials = reviewRCTVSSR(folder)
% Check the displayed image sequence independently of the requested markers.
% Supply the output directory of manual_master_timing in rct1 mode.
    blocks = dir(fullfile(folder,'*','vis_ss','timing.mat'));
    assert(~isempty(blocks),'No recorded VSSR blocks.')
    results = cell(numel(blocks),1);
    for b = 1:numel(blocks)
        run = blocks(b).folder;
        input = load(fullfile(run,'input.mat'),'row');
        [~,frames,events,quality] = teReviewTiming(fullfile(run,'timing.mat'));
        assert(~quality.overflow && ~quality.invalid)
        owners = unique(frames.Owner,'stable');
        assert(numel(owners)==height(input.row))
        markers = startsWith(string(events.Event),{'FLICKER_','ICON_'});
        assert(all(isfinite(events.Presentation(markers))))
        rows = nan(numel(owners),10);

        for k = 1:numel(owners)
            target = input.row.freq(k);
            indices = find(frames.Owner==owners(k));
            visible = frames.BufferedStimuli(indices)>0;
            onset = indices(find(diff(visible)>0)+1);
            offset = indices(find(diff(visible)<0)+1);
            patch = indices(find(diff(frames.LightPatchWhite(indices))>0)+1);
            thisTrial = ismember(events.Presentation,indices);
            name = string(events.Event);
            assert(isequal(onset,patch) && numel(onset)==5*target)
            assert(isequal(onset,events.Presentation(thisTrial & name=="FLICKER_ONSET")))
            assert(isequal(offset,events.Presentation(thisTrial & name=="FLICKER_OFFSET")))
            assert(isequal(onset(1),events.Presentation(thisTrial & startsWith(name,"ICON_ONSET"))))
            finish = events.Presentation(thisTrial & name=="ICON_OFFSET");
            assert(isscalar(finish) && finish>offset(end))

            times = frames.VBLSecs(onset);
            hz = (numel(times)-1)/(times(end)-times(1));
            phaseMs = 1000*(times-times(1)-(0:numel(times)-1)'/target);
            intervals = 1000*diff(frames.VBLSecs(onset(1):finish));
            rows(k,:) = [input.row.block(k) k target numel(onset) hz ...
                prctile(abs(phaseMs),95) max(abs(phaseMs)) ...
                nnz(intervals>15) max(intervals) frames.VBLSecs(finish)-times(1)];
        end
        results{b} = rows;
    end
    trials = array2table(vertcat(results{:}),'VariableNames', ...
        {'Block','Trial','TargetHz','Onsets','Hz','PhaseP95Ms','PhaseMaxMs', ...
        'LongIntervals','MaxIntervalMs','DurationSecs'});
end
