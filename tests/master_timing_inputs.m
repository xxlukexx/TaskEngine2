function row = master_timing_inputs(pres,root,stage,name,row,block)
% Set up one known stimulus condition per task. The synthetic inputs are
% for code coverage. The master orders and participant files stay unchanged.
    if nargin<6, block = table; end
    media = fullfile(root,name,'stimuli');
    private = fullfile(stage,'stimuli');
    mkdir(private)
    pres.Paths([name '_stim']) = private;
    events = [name '_defineEvents'];
    if isfile(fullfile(stage,[events '.m']))
        if strcmp(name,'audgate')
            audgate_defineEvents(pres.Events,'pip')
        else
            feval(events,pres.Events)
        end
    end
    if ~isempty(block) && strcmp(block.Type{1},'NestedList')
        if strcmp(name,'vis_ss')
            source = fullfile(fileparts(fileparts(root)),'_packages','arbaclofen','tasks',name);
            media = fullfile(source,'stimuli');
            lists = load(fullfile(source,'vis_ss_blocks.mat'),'vis_ss_blocks');
            row = lists.vis_ss_blocks(block.Target{1}).Table;
            names = unique(row.stim);
        else
            assert(strcmp(name,'faceerp'))
            lists = load(fullfile(root,name,'faceerp_blocks.mat'),'faceerp_blocks');
            % The nine conditions recur in a specific 36-trial order.
            list = lists.faceerp_blocks(block.Target{1});
            [indices,row] = list.SampleFromList(block.StartSample,block.NumSamples);
            assert(isequal(indices,list.OrderType))
            names = unique(row.StimImage);
            addFiles('img_faceerp_icon*.png')
        end
        assert(height(row)==block.NumSamples && block.StartSample==1)
        for k = 1:numel(names), addStim(names{k}), end
        return
    end
    switch name
        case 'between'
            row.Key = {'between01.mp4'};
            addStim(row.Key{1})
        case 'breakimg'
            addStim('preschooler/breakimg_00001.jpg')
        case 'dancingladies'
            row.Video = {'01.mov'};
            addStim(row.Video{1})
        case 'emotion'
            row.Emotion = {'happy'};
            addStim('EN/emo_hap_en.mp4')
        case 'geopref'
            row.Key = {'geopref.mp4'};
            addStim(row.Key{1})
        case 'image'
            row.Key = {'still.png'};
            row.Duration = 1;
            row.Fixation = false;
            addStim(fullfile(root,'vis_ss','stimuli','img_vis_ss_00001.png'),'still.png')
        case 'ms_biomotion'
            row.Key = {'UPSYNC_up_left.mp4'};
            addStim(row.Key{1})
        case 'ns_50faces'
            addStim('50faces.mov')
        case 'ns_dollhouse'
            addStim('dollhouse.m4v')
        case 'ns_pip_local_lang'
            row.Key = {'ns_pip_local_lang_placeHolder.mp4'};
            addStim(row.Key{1})
        case 'ns_pip_peppa'
            row.Key = {'fr'};
            addStim('FR/ns_pip_peppa_fr.mp4')
        case 'plr'
            row.Stimulus = {'pupilReflex_40.mov'};
            addStim(row.Stimulus{1})
        case 'popout'
            row.Key = {'POPOUT1.png'};
            row.Music = false;
            row.Duration = 2;
            addStim(row.Key{1})
        case 'reading'
            addStim('reading_en.mp4')
        case 'resting_sensor'
            row.Key = {'RESTING_SENSOR_VID1.mp4'};
            addStim(row.Key{1})
        case 'restingvideos2'
            row.Key = {'FACE_EN.mp4'};
            if ~isempty(block) && strcmp(block.Key{1},'nonsocial'), row.Key = {'TOY_EN.mp4'}; end
            addStim(row.Key{1})
        case 'speechpic'
            row.Key = {'SPEECHPIC01.png'};
            addStim(row.Key{1})
            addStim('1000Hz_100ms.wav')
            addStim('1200Hz_100ms.wav')
        case 'static_social'
            row.Stimulus = {'STATIC1.jpg'};
            addStim(row.Stimulus{1})
        case 'video'
            row.Key = {'between01.mp4'};
            addStim(fullfile(root,'between','stimuli',row.Key{1}))
        case 'vis_ss'
            row.Stim = {'img_vis_ss_00001.png'};
            row.Trial = 2;
            row.Duration = 3;
            row.Freq = 15;
            addStim(row.Stim{1})
        case 'antisaccade'
            row.Duration = {'3'};
            row.Side = {'left'};
            addFiles('*.png')
            addFiles('*.wav')
        case 'et_hab'
            row.Image = {'hab_int_01.png'};
            row.Condition = {'INTERESTING'};
            row.MaxNumLooks = 1;
            % The task itself reads this spelling.
            row.MaxDuation = 5;
            addStim(row.Image{1})
            addStim('loom/loom01.wav')
            addStim('loom/loom01.png')
            addStim('music/SI_SONG5.wav')
        case 'faceerp'
            row.StimImage = {'img_faceerp_face_asian.png'};
            row.Orientation = {'upright'};
            row.PlayMusic = false;
            row.Event = {'FACE_ASIAN_UPRIGHT_ONSET'};
            addStim(row.StimImage{1})
            addStim('img_faceerp_icon00001.png')
        case 'fasterp'
            row.TrialType = {'checkerboard'};
            row.Orientation = {'upright'};
            addStim('cb_BW_4.png')
            addStim('songs/song_fasterp_00001.wav')
        case 'fleetingfilms'
            row.Picture1 = {'10053'};
            row.Picture2 = {'10083'};
            row.Picture3 = {'106063'};
            row.Adjective = {'happy'};
            row.Correct = 1;
            addStim('10053.jpg')
            addStim('10083.jpg')
            addStim('106063.jpg')
            addStim('_adjectives01_EN/happy.png')
            addStim('_instructions_EN/ff_fixation.png')
            addStim('_instructions_EN/ff_response123.png')
            addStim('_instructions_EN/ff_spacebar.png')
        case 'fomo'
            row.TrialType = {'form'};
            addStim('toy1.png')
        case 'foodpref'
            row.Image = {'-1589506563062708181.png'};
            row.BlockType = {'experiment'};
            row.BlockNo = 1;
            row.ProbeSide = 1;
            addStim(fullfile('experiment','critical',row.Image{1}))
            addStim('probes/probe_left.png')
            addStim('probes/probe_right.png')
        case 'gap'
            row.Side = {'1'};
            row.Condition = {'overlap'};
            addStim('adult/img_gap_cs_clock.png')
            addStim('adult/img_gap_cloud.png')
            addStim('adult/img_gap_cartoon01.png')
            addStim('adult/snd_gap_cs01.wav')
            addStim('adult/snd_gap_ps01.wav')
            addStim('adult/snd_gap_rew01.wav')
        case 'ms'
            row.Duration = {'3'};
            row.Side = {'left'};
            addFiles('*.png')
            addFiles('*.wav')
        case 'ns_cont'
            row.Contingency = 100;
            row.TrialType = {'reward'};
            row.RewardType = 1;
            row.BgColour = {[40 40 40]};
            for k = 1:4
                addStim(sprintf('child/ns_cont_ball_ss1_%05d.png',k))
            end
            addStim('ns_cont_fix.png')
            addStim('ns_cont_rew_ss1.wav')
        case 'rocket'
            row.Velocity = 15;
            row.Occlude = true;
            row.StartSide = {'left'};
            row.Background = {'rocket_sky01.png'};
            row.Occluder = {'rocket_cloud01.png'};
            addFiles('*.png')
        case 'vissearch_ox'
            row.Key = {'+1.png'};
            addStim(row.Key{1})
            mkdir(fullfile(private,'aois'))
            copyfile(fullfile(media,'aois','+1.png.mat'),fullfile(private,'aois'))
        case 'vissearch2'
            % First conjunction condition in vissearch2_block.
            row.Duration = 4;
            row.SetSize = 9;
            row.NumColour = 4;
            row.NumShape = 4;
            files = [dir(fullfile(media,'img_vs_*.png'));dir(fullfile(media,'snd_vs_*.mp3'));...
                dir(fullfile(media,'snd_vs_*.wav'))];
            for k = 1:numel(files)
                addStim(files(k).name,files(k).name(8:end))
            end
        case 'resting_pond'
            row.Key = {'abstract#0.03'};
            if ~isempty(block) && strcmp(block.Key{1},'fixation')
                row.Key = {'fixation#0.03'};
                addStim('img_resting_pond.png')
            else
                addStim('vid_resting_pond.mp4')
            end
        case 'resting_sleep'
            % Two operator Tabs confirm the early finish.
        case 'tactgate'
            row.TactorPort = {pres.Tracker.TactorPort};
            addStim('babyanimals/tactgate_video.mp4')
        case 'audgate'
            row.NumSamples = 1;
            addStim('videos/ben_and_holly/ben_holly.mp4','auditory_video1')
            copyfile(fullfile(media,'*100ms.wav'),private)
        case 'aud_ss'
            row.Key = {'AdaScientist.mp4'};
            addStim(row.Key{1})
            data = load(fullfile(root,name,'aud_ss_order.mat'),'aud_ss_order','aud_ss_isi');
            aud_ss_order = data.aud_ss_order(1:3);
            aud_ss_isi = data.aud_ss_isi(1:3);
            save(fullfile(stage,'aud_ss_order.mat'),'aud_ss_order','aud_ss_isi')
        case 'oddball_pond'
            addStim('videos/ben_and_holly/ben_holly.mp4','auditory_video1')
            copyfile(fullfile(media,'T*.wav'),private)
            data = load(fullfile(root,name,'oddball_pond_order.mat'),'oddball_pond_order');
            oddball_pond_order = data.oddball_pond_order(1:2);
            save(fullfile(stage,'oddball_pond_order.mat'),'oddball_pond_order')
        case 'ph2_mmn'
            row.NumSamples = 3;
            addFiles('*.wav')
            copyfile(fullfile(media,'ph2_mmn_order.mat'),private)
        case 'singing'
            row.Type = {'ECK'};
        case 'consat'
            % The task generates gratings at runtime.
        otherwise
            error('TE:MissingFixture','No representative input for %s.',name)
    end

    function addFiles(pattern)
    % The task chooses among the prepared variants at run time.
        matches = dir(fullfile(media,pattern));
        assert(~isempty(matches),'No stimulus matches %s.',pattern)
        for j = 1:numel(matches)
            addStim(matches(j).name)
        end
    end

    function addStim(relative,key)
    % Load the staged file with the key the task will actually request.
        [~,base,ext] = fileparts(relative);
        if nargin<2, key = [base ext]; end
        source = fullfile(media,relative);
        if isfile(relative) && startsWith(relative,root)
            source = relative;
        end
        destination = fullfile(private,[base ext]);
        copyfile(source,destination)
        pres.LoadStim(destination,key,name)
    end
end
