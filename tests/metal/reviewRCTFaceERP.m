function trials = reviewRCTFaceERP(folder)
% Compare FaceERP's three event times with the participant frames in a
% Metal rehearsal. A logged patch rise identifies a frame in the composite.
% Only a camera or light sensor can establish when its pixels became visible.

    blocks = dir(fullfile(folder,'*','faceerp','timing.mat'));
    assert(~isempty(blocks),'No FaceERP timing recordings.')
    native = readtable(fullfile(folder,'metal','frames.csv'));
    results = cell(numel(blocks),1);
    previous = 0;

    for b = 1:numel(blocks)

        file = fullfile(blocks(b).folder,blocks(b).name);
        [~,f,e,q] = teReviewTiming(file);
        assert(~q.invalid && ~q.overflow && abs(q.intervalSecs-.010)<1e-8)

        % Check the native timestamps independently of TE event matching.
        first = find(abs(native.Presented-f.VBLSecs(1))<1e-7);
        assert(isscalar(first) && first>previous)
        rows = first+(0:height(f)-1)';
        assert(all(native.Callback(rows)==1) && ...
            all(abs(native.Presented(rows)-f.VBLSecs)<1e-7))
        previous = rows(end);

        % The RCT1 fixtures send three log markers per trial, in addition
        % to the initial operator markers. Check labels, ownership and patch.
        stimulus = startsWith(string(e.Event),{'FACE_','HOUSE_'});
        phase = stimulus | strcmp(e.Event,'FACEERP_FIXATION_ICON') | ...
            strcmp(e.Event,'FACEERP_BLANK_ONSET');
        e = e(phase & strcmp(e.Relay,'log'),:);
        owners = unique(f.Owner,'stable');
        n = numel(owners);
        assert(height(e)==3*n)
        marker = reshape(e.Presentation,3,n)';
        patch = find(diff([0;f.LightPatchWhite])>0);
        assert(isequal(patch,e.Presentation) && ...
            all(e.TrialGUID==f.TrialGUID(patch)))
        assert(all(strcmp(e.Event(1:3:end),'FACEERP_FIXATION_ICON')) && ...
            all(strcmp(e.Event(3:3:end),'FACEERP_BLANK_ONSET')))
        icon = marker(:,1);
        image = marker(:,2);
        blank = marker(:,3);
        assert(isequal(f.Owner(icon),owners) && isequal(f.Owner(image),owners) && ...
            isequal(f.Owner(blank),owners))
        assert(all(f.BufferedStimuli(icon)>0 & f.BufferedStimuli(image)>0 & ...
            f.BufferedStimuli(blank)==0))

        % Measure the errors against the confirmed drawable on the same
        % frame. Dispatch time measures relay delay and has a separate clock.
        errors = reshape(1000*(e.EventTE-f.FlipTE(patch)),3,n)';
        delays = reshape(1000*(e.DispatchSecs-f.VBLSecs(patch)),3,n)';
        t = f.VBLSecs;
        exposure = 1000*(t(blank)-t(image));
        setup = 1000*(t(icon)-t(icon-1));
        nextIcon = [1000*diff(t(icon));nan];
        nextImage = [1000*diff(t(image));nan];

        % Count intervals from icon to the final blank redraw. Measure
        % trial spacing separately so preparation time stays visible.
        last = [find(diff(f.Owner)~=0);height(f)];
        pairs = last-icon;
        elapsed = t(last)-t(icon);
        long = zeros(n,1);
        for j = 1:n
            frames = icon(j):last(j);
            long(j) = nnz(diff(t(frames))>.015);
        end
        queued = isnan(f.MainWaitSecs(image));
        results{b} = table(repmat(b,n,1),(1:n)',string(e.Event(2:3:end)), ...
            queued,pairs,elapsed,long,setup,nextIcon,nextImage,exposure, ...
            errors(:,1),errors(:,2),errors(:,3),delays(:,1),delays(:,2),delays(:,3), ...
            'VariableNames',{'Block','Trial','Stimulus','Queued','Pairs', ...
            'ElapsedSecs','Long','SetupMs','NextIconMs','NextImageMs', ...
            'ExposureMs','IconErrorMs','ImageErrorMs','BlankErrorMs', ...
            'IconDispatchMs','ImageDispatchMs','BlankDispatchMs'});
    end
    trials = vertcat(results{:});
end
