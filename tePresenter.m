% v0.91 BETA
% to-do 
%   -   error checking on destructor
%   -   fix error on closing window
%   -   listeditor: respond to row type change by altering icon
classdef tePresenter < handle

    properties
        % collections
        Paths teCollection
        Tasks teCollection
        Stim teCollection
        Lists teListCollection
        Tracker teTracker
        Keyboards teCollection
        EventRelays teCollection
        % Configure before StartSession. Suppress temporarily during
        % timing-critical blocks without stopping ordinary EEG markers.
        EEGHeartbeatEnabled (1,1) logical = false
        EEGHeartbeatInterval = 8
        EEGHeartbeatCodes = 224:239
        EEGHeartbeatSuppressed (1,1) logical = false
        Events teEventCollection
        % eye tracker
        EyeTracker
        % screen/window-based
        MonoScreenResolution = [600, 338] 
        % utilities
        ShowTestPattern = false
        EchoLog = false
        FullDebugOutput = false
        DisableOpenGLErrorChecking = false
        ClearCommandWindowDuringListExecution = true
        MapMaximumDisplayHeight = 25;
        DisableKeyboardDuringSession = true
        SilentMode = false
        DisableKeyboard = false
        StampVideoOnSessionStart = true      
        DisableTextDrawing = false;
        EnableWindowCopy = false;
        % et calibration
        ETCalibPoint
        ETPosthocCalibrationEnabled = false
        ETPosthocCalibrationFrequencySecs = 300
        ETCalibStartSize = 8
        ETCalibEndSize = .25
        ETCalibDurWait = 1.2
        ETCalibDurShrink = 1.3
        ETCalibDurMeasure = 2
        ETCalibMoveVelocity = 25
        ETCalibMoveSize = 1
        ETCalibMinValidAccuracyDeg = 2
        ETCalibMinValidPrecisionDeg = 3
        ETCalibBackgroundColour = [255, 255, 255]
        % psychportaudio
        PsychPortAudioDeviceIndex 
        % drawing options
        DrawGazeOnMainWindow = false
        DrawETFaceOnMainWindow = false
        DrawCalibOnMainWindow = false
        DrawGazeOnPreview = true
        DrawAOIsOnPreview = true
        DrawEyeTrackerInfoOnPreview = true
        DrawCalibOnPreview = false
        DrawGazeOffscreenMessage = true
        DrawTimingOnPreview = true
        DrawPreviewOnMainWindow = false
        % Only the operator's preview can sacrifice synchronisation.
        % 'queued' requests retrace without waiting, 'immediate' allows
        % tearing, 'blocking' collects both displays' flip timestamps.
        PreviewFlipMode (1,:) char {mustBeMember(PreviewFlipMode, ...
            {'blocking', 'queued', 'immediate'})} = 'immediate'
        PreviewMaxFPS (1,1) double {mustBePositive} = Inf
        EnableFastDrawBuffer = true
        % On Metal allow one unconfirmed frame between calls. Set false
        % before opening for the original synchronous timestamp contract.
        MetalAsync (1,1) logical = true
        % messaging
        ExitTrialNow = false
        PauseRequested = false
        CalibRequested = false
        % trial/list
        CurrentVariables = struct
        HandleTrialErrors = true
        % light patch
        LightPatchEnabled = false
        LightPatchPositionPreset = 'bottomleft'
        LightPatchSize = [80, 80]
        LightPatchAutoOff = .2
    end
    
    properties (SetAccess = private)
        PresentationClock = []
        MetalActive = false
        % lsl
        LSL_Library
        % pause
        Paused = false
        % eye tracking
        ETPosthocCalibrationResults
        ETCalibrationResults
        TaskLayerPtr
        CurrentDrawing
%         % posix timestamps offset
%         PosixTimeOffset
    end
    
    properties (Dependent)
        MonitorNumber
        MonitorSize
        WindowMode
        BorderlessWindowPosition
        BorderlessPreviewPosition
        MonoScreenMode
        DrawingSize
        DrawingAspectRatio
        SkipSyncTests
        WindowLimitEnabled 
        WindowLimitSize 
        WindowLimitBorderColour
        PreviewInWindow
        PreviewMonitorNumber
        PreviewPositionPreset
        PreviewScale
        PreviewDrawMode
        PTBWindowPtr
%         CameraInWindow = false
%         CameraMonitorNumber
%         CameraPosition
%         CameraResolutionX
%         CameraResolutionY        
        RecordScreen 
        ScreenRecordingScale
        Animating 
        % drawing
        BackColour 
        EyeTrackerPreviewGazeHistory
        % timing
        TimingData
        % eye tracker
        ETDriftGridSize
    end

    properties (Dependent, SetAccess = private)
        % screen/window-based
        WindowPtr
        PreviewWindowPtr
        WindowOpen
        Resolution
        TargetFPS
        TargetFrameTime
        FPS
        FrameTime
        LightPatchStatus
        % scaling
        CmPerPx
        PxPerCm
        % stim
        TexturesInUse
        MoviesInUse
        % task
        CurrentTask
        CurrentTrial
        CurrentTrialGUID
        % log
        Log 
        % keyboard
        ActiveKeyboard        
    end
    
    properties (Access = private)
        % screen/window-based
        ptr
        prMonitorNumber
        prMonitorSize
        prWindowMode = 'fullscreen'
        prBorderlessWindowPosition
        prBorderlessPreviewPosition
        prBorderlessDimensions
        prMonoScreenMode = false
        prSkipSyncTests
        prWindowOpen = false
        prPreviewWindowOpen = false
        prWindowPtr
        prPreviewMonitorNumber
        prPreviewOpen = false
        prPreviewPtr
        prPreviewInWindow = false 
        prPreviewPosition 
        prPreviewPositionPreset = 'bottomright'
        prPreviewScale = .2
        prPreviewScaledFontSize = 16;
        prDrawPaneOpen = false
        prPreviewDrawMode = 'composite'
%         prCameraWindowOpen = false
%         prCameraMonitorNumber
%         prCameraOpen = false
%         prCameraWindowPtr
%         prCameraInWindow    
%         prCameraResolutionX = 600
%         prCameraResolutionY
%         prCameraPosition = [0, 0]
%         prCameraPositionPreset 
        prCameraDeviceID = 0
        prCameraDevicePtr = nan
        prCameraTexturePtr = nan
        prCameraResolutionX = 360
        prCameraResolutionY
%         prCameraTextureTimestamp = nan
        prInitialPreferences
        prWindowPriority
        prWindowVRAM
        prKeyboardQueues = []
        prSuppressingKeys = false
        prPrepareOnOpen = {}
        prWindowLimitEnabled = false
        prWindowLimitSize = [10, 10]
        prWindowLimitOpen = false
        prWindowLimitBorderColour = [000, 000, 000]
        prFrameTime
        prAnimating = false
        % layers
        prLayers
        prLayerCurrentZ = 1
        % drawing
        prDrawBuffer
        prDrawBufferStim
        prDrawBufferIdx = 1
        prPTBBuffer
        prPTBBufferIdx = 1
        prBackColour = [128, 128, 128]
        prEyeTrackerPreviewGazeHistory = .5
        prEyeTrackerPreviewGazeRadius = 30
        prNextFlipDue = []
        prMoviesCurrentlyPlaying
        prETFaceAngle = 0
        prDisableStimulusDrawing = false
        prDoSchematic = false
        prDoComposite = true
        % light patch
        prLightPatchStatus = false
        prLightPatchOnset = nan
        prPatchFlips = nan
        % sound
        prSoundDevicePtr
        prSoundBuffer
        prSoundBufferStim
        prSoundBufferIdx = 1
        % session management
        prFrameEvents = {}
        prFrames = {}
        prPlaying = false
        prPendingMetalID = 0
        prPendingTimingRow = 0
        prPendingReturn = nan
        prEEGHeartbeat = []
        prSessionStarted = false
        prSessionStartTime = nan;
        prListExecutionTime = nan;
        prListExecutionStartSample 
        % screen capture
        prRecordScreen = false
        prCaptureStarted = false
        prCapturePtr
        prCaptureTexturePtr
        prScreenRecordingScale = .5 
        prCaptureRes
        % scaling
        prScalingValid = false
        prCmPerPx
        prPxPerCm
        % log
        prLog = {}
%         prLogTable
        prLogIdx = 1 
        prLogListener
%         prLogBuffer
%         prLogBufferIdx = 1
        % timing
        prTimingBuffer
        prTimingIdx
        prFirstTimingFrame = true
        prLastPreviewRequest = -Inf
        % task
        prCurrentTask 
        prCurrentTrial
        prCurrentTrialGUID
        % list editor
        prEditingList = false
        prListEditorTableVP
        % internal stim
        prTexture_ETFace = nan
        prTexture_ETFaceBoth = nan
        prTexture_ETFaceNone = nan
        prTexture_ETFaceLeft = nan
        prTexture_ETFaceRight = nan
        prTexture_ETFaceOutline = nan
        prAR_ETFace 
        % keyboards
        prKeyboardAssignment teCollection
        prActiveKeyboard = []
        prKB_empty = true
        prKeyboardRole
        prKeyboardReplay
        prKB_lastPress
        prKB_lastRelease
        prQuitRequestLevel = 0
        prReplayQuitLevel = 0
        % eye tracker
        prETDriftGridSize
        prETDriftPoints
        prETCalibDef = [...         % [x, y, validity]
            0.100,  0.100   ;...
            0.900,  0.100   ;...
            0.100,  0.900   ;...
            0.900,  0.900   ;...
            0.500,  0.500   ];    
        prETCalibStatus
        prCalibDebug
        prETPHCLastOffset = teGetSecs
    end
    
    properties (Constant)
        % general
        CONST_VERSION_NO = 1.0
        CONST_VERSION_STR = 'alpha.1'
        CONST_DEF_BUFFER_SIZE = 1e5;
        CONST_DEF_DRAW_BUFFER_SIZE = 1e3;
        CONST_SUPPORTED_STIM_FORMATS = {'PNG', 'TIF', 'TIFF', 'GIF',...
            'JPG', 'JPEG', 'WAV', 'MP3', 'MOV', 'MP4', 'MPEG4', 'AVI',...
            'MKV', 'M4V'}
        CONST_TIMING_VARIABLES = {'Onset', 'Draw', 'CaptureScreen',...
            'Stimuli', 'Housekeeping', 'KB', 'Eyetracker', 'Preview',...
            'FlipOnset', 'StimOnset', 'FlipOffset', 'FrameTime',...
            'Beampos', 'Missed',...
            'EntrySecs', 'DrawStartSecs', 'CompositeStartSecs',...
            'SubmitSecs', 'SubmittedSecs', 'PreviewStartSecs',...
            'PreviewCompositeSecs', 'PreviewSubmitSecs', 'PreviewSubmittedSecs',...
            'MainReturnedSecs', 'PreviewWaitSecs', 'PreviewReturnedSecs',...
            'FinishedSecs', 'VBLSecs', 'StimSecs', 'FlipEndSecs',...
            'PreviewVBLSecs', 'PreviewStimSecs', 'PreviewFlipEndSecs',...
            'PreviewMissed', 'PreviewBeampos', 'FirstInBlock',...
            'MainWaitSecs', 'PreviewSyncLevel',...
            'BufferedStimuli', 'LightPatchWhite'};
        % paths
        CONST_PATH_ICONS        =...
            fullfile(fileparts(which('tePresenter')), 'assets', 'icons')
        CONST_PATH_ET           =...
            fullfile(fileparts(which('tePresenter')), 'assets', 'eyetracker')
        CONST_PATH_SPLASH       =...
            fullfile(fileparts(which('tePresenter')), 'assets', 'splash.png')
        CONST_PATH_FIXATIONS    =...
            fullfile(fileparts(which('tePresenter')), 'assets', 'fixation')
        CONST_PATH_ATTENTION    =...
            fullfile(fileparts(which('tePresenter')), 'assets', 'attention')
        
        CONST_ETFACE_PREVIEW_SCALE = 0.3
        CONST_TIMING_PREVIEW_W = 700
        CONST_TIMING_PREVIEW_H = 200
        CONST_MULTISAMPLE = []
        % colours
        COL_BG                  = [128, 128, 128]
        COL_LABEL_BG            = [030, 000, 080]
        COL_LABEL_FG            = [210, 210, 230] 
        COL_LABEL_HIGHLIGHT     = [250, 210, 040]
        COL_ET_LEFT             = [066, 133, 244]
        COL_ET_RIGHT            = [125, 179, 066]
        COL_ET_AVG              = [213, 008, 000]
        COL_ICON_LIST           = [175, 175, 175]
        COL_ICON_TRIAL          = [001, 155, 229]
        COL_ICON_FUNCTION       = [125, 180, 065]
        COL_ICON_ECK            = [240, 147, 000]
        COL_ICON_NESTEDLIST     = [189, 106, 229]
        COL_AOI_LIGHT           = [245, 145, 110]
        COL_AOI_DARK            = [247, 202, 024]
        COL_TE_PURPLE           = [154, 018, 179]
        COL_TE_DARKPURPLE       = [102, 012, 119]
        % keyboard shortcuts
        KB_ATTGRAB_A            =   'a'         % aud attention getter
        KB_ATTGRAB_V            =   'v'         % vis attention getter
        KB_ATT                  =   'UpArrow'   % participant inattentive
        KB_INATT                =   'DownArrow' % participant inattentive
        KB_PAUSE                =   'p'
        KB_MOVEON               =   'Tab'
        KB_MOVEBACK             =   'ESCAPE'
        KB_QUIT                 =   'q'
        KB_ET_RECALIBRATE       =   'r'
        KB_TASK_BACK            =   '-_'
        KB_TASK_FORWARD         =   '=+'
        % alpha blending
        CONST_ALPHA_BLEND_FACTOR_SRC = 'GL_SRC_ALPHA';
%         CONST_ALPHA_BLEND_FACTOR_SRC = 'GL_ONE';
        CONST_ALPHA_BLEND_FACTOR_DEST = 'GL_ONE_MINUS_SRC_ALPHA';        
    end

    properties (Hidden)
        SkipAllFixations = false;
    end
    
    methods
        
      % constructor
        function obj = tePresenter(varargin)
            
        % display title and version
        
            teTitle('\n\tTask Engine\n\tVersion %s (%s)\n',...
                sprintf('%.1f',obj.CONST_VERSION_NO), obj.CONST_VERSION_STR);
            teLine;
            
            % splash screen
            figSplash = SplashScreen('Task Engine 2', obj.CONST_PATH_SPLASH,...
                'ProgressBar', 'on', 'ProgressRatio', 0);
            % Close the splash even if a dependency fails during startup.
            splashCleanup = onCleanup(@() delete(figSplash));
            
        % init eye tracker - note this won't do anything useful unless it
        % is overwritten with a subclass (such as teEyeTracker_tobii)
        
            obj.EyeTracker = teEyeTracker;
            
%         % calculate offset to convert teGetSecs timestamps to Posix time
%         
%             obj.UpdatePosixOffset;
            
        % init log
        
            % listener
            addlistener(obj.EyeTracker, 'AddLog',...
                @obj.Log_listener);
            % storage
            obj.prLog = cell(obj.CONST_DEF_BUFFER_SIZE, 1);
            
            % startup message
            obj.AddLog('data', 'Task Engine starting up',...
                'source', 'presenter', 'topic', 'housekeeping');
            
            % init collections
            obj.Paths                           = teCollection('char');
            obj.Paths.StoreItemsAsDynamicProperties = true;
            obj.Tasks                           = teCollection('teTask');
            obj.Tasks.ChildProps                = {'Functions'};
            obj.Tasks.ReturnKeyAsNameProp       = true;
            obj.Stim                            = teCollection('teStim');
            obj.Stim.ChildProps                 = { 'Task',...
                                                    'Type',...
                                                    'isMovie',...
                                                    'isSound',...
                                                    'Playing',...
                                                    'NeedsTimestamp'...
                                                   };
            obj.Stim.ReturnKeyAsNameProp        = true;
            obj.Lists                           = teListCollection;
            obj.Keyboards                       = teCollection('struct');
            obj.EventRelays                     = teCollection('teEventRelay');
            obj.Events                          = teEventCollection;
            
            % init standard events
            obj.Events('SYNC')                      = struct('eeg', 247);
            obj.Events('SKIPPED')                   = struct('eeg', 248);
            obj.Events('ATTENTION_GETTER_AUDITORY') = struct('eeg', 249);
            obj.Events('ATTENTION_GETTER_VISUAL')   = struct('eeg', 250);            
            obj.Events('PAUSE_ONSET')               = struct('eeg', 251);
            obj.Events('PAUSE_OFFSET')              = struct('eeg', 252);
            obj.Events('GC_FIXATION_ONSET')         = struct('eeg', 253);
            obj.Events('GC_FIXATION_OFFSET')        = struct('eeg', 254);
            
        % process registry (if one has been passed)
        
            isReg = find(cellfun(@(x) isa(x, 'teRegistry'), varargin));
            if length(isReg) == 1
                % registry found
                reg = varargin{isReg};
                obj.ImportFromRegistry(reg)
            elseif length(isReg) > 1
                error('More than one teRegistry instance was passed to tePresenter. This is not supported.')
            end
            
        % check dependencies 
        
            % check Psychtoolbox is installed
            AssertOpenGL
            
            % check that lmtools is in the path
            if ~exist('Assertlmtools', 'file')
                error('lmtools package not found in the Matlab path.')
            end
            
            % check that lab streaming layer is in the path
            if ~exist('lsl_loadlib', 'file')
                error('Lab streaming layer (specifically lsl_loadlib.m) not found in the Matlab path.')
            end
            % load the lsl library
            obj.LSL_Library = lsl_loadlib;
            teEcho('Loaded the Lab Streaming Layer library.\n');
            
            % check that zxing can be found
            try
                path_te = fileparts(which('tePresenter'));
                javaaddpath(fullfile(path_te, 'zxing/core-3.3.3.jar'))
                javaaddpath(fullfile(path_te, 'zxing/javase-3.3.3.jar'))   
                addpath(fullfile(path_te, 'zxing'))
            catch ERR_zxing
                error('Error loading zxing library, error was:\n\n%s',...
                    ERR_zxing.message)
            end
            
        % set up event relays

            myPath = which('tePresenter');
            [myPath, ~, ~] = fileparts(myPath);
            relayPath = fullfile(myPath, 'event_relays');
            addpath(relayPath);
 
            % PTB preferences belong to MATLAB and survive a presenter.
            % Capture them once, before any setter can change them repeatedly.
            prefs = {'Verbosity', 'TextRenderer', 'SkipSyncTests', ...
                'VisualDebugLevel', 'ConserveVRAM'};
            for k = 1:numel(prefs)
                obj.prInitialPreferences.(prefs{k}) = Screen('Preference', prefs{k});
            end
            try
                obj.initialiseRuntime(varargin{:})
            catch err
                obj.releaseRuntime
                rethrow(err)
            end
        end
    end

    methods (Access = private)

        function prepareEEGHeartbeat(obj)
        % Validate the dictionary before any relay starts recording. Keep
        % the task RNG independent of the sequence used to align recordings.
            obj.prEEGHeartbeat = [];
            if ~obj.EEGHeartbeatEnabled, return, end

            interval = obj.EEGHeartbeatInterval;
            codes = obj.EEGHeartbeatCodes;
            validateattributes(interval, {'numeric'}, {'real','scalar','positive','finite'})
            validateattributes(codes, {'numeric'}, ...
                {'real','vector','nonempty','finite','integer','>=',1,'<=',255})
            codes = double(codes(:)');
            if numel(unique(codes)) ~= numel(codes)
                error('tePresenter:HeartbeatCodes', 'Heartbeat codes must be unique.')
            end
            relay = obj.EventRelays('eeg');
            if isempty(relay) || ~isprop(relay, 'LastSuccessfulSend')
                error('tePresenter:HeartbeatRelay', ...
                    'Enable heartbeats only with an EEG relay reporting LastSuccessfulSend in GetSecs.')
            end
            for k = 1:obj.Events.Count
                event = obj.Events.Items{k};
                if isfield(event, 'eeg') && isnumeric(event.eeg) && ...
                        any(ismember(event.eeg(:), codes))
                    error('tePresenter:HeartbeatCodeCollision', ...
                        'Heartbeat code already registered for %s.', obj.Events.Keys{k})
                end
            end

            seed = mod(floor(GetSecs * 1e6), 2^32);
            stream = RandStream('mt19937ar', 'Seed', seed);
            sequence = codes(randi(stream, numel(codes), 1, 4096));
            obj.prEEGHeartbeat = struct('interval', double(interval), 'codes', codes, ...
                'seed', seed, 'sequence', sequence, 'counter', 0, ...
                'runID', GetGUID, 'relay', relay);
        end

        function checkEEGCode(obj, code)
        % Include late registrations and codes sent directly by a task.
            if isnumeric(code) && any(ismember(code(:), obj.prEEGHeartbeat.codes))
                error('tePresenter:HeartbeatCodeCollision', ...
                    'The task tried to send a reserved EEG heartbeat code.')
            end
        end

        function sendEEGHeartbeatAfterFlip(obj, flipTimeLocal, flipTime)
        % After a quiet interval send one marker, never a backlog. An
        % ordinary EEG marker restarts the interval even during suppression.
            beat = obj.prEEGHeartbeat;
            relay = beat.relay;
            previous = obj.prSessionStartTime;
            if isfinite(relay.LastSuccessfulSend)
                previous = max(previous, relay.LastSuccessfulSend);
            end
            before = GetSecs;
            if before - previous < beat.interval, return, end

            if relay ~= obj.EventRelays('eeg')
                error('tePresenter:HeartbeatRelay', 'EEG relay changed during the session.')
            end
            counter = beat.counter + 1;
            index = mod(counter - 1, numel(beat.sequence)) + 1;
            code = beat.sequence(index);
            label = sprintf('EEG_HEARTBEAT_%03d', code);
            try
                relay.SendEvent(code, flipTime + (before - flipTimeLocal), 'sync_heartbeat');
                after = GetSecs;
                sent = relay.LastSuccessfulSend;
                if ~isscalar(sent) || ~isfinite(sent) || sent < before || sent > after
                    error('tePresenter:HeartbeatTime', 'Relay did not confirm the heartbeat write.')
                end
            catch err
                failure = MException('tePresenter:EEGRelayFailure', ...
                    'EEG heartbeat delivery failed. %s', err.message);
                throw(addCause(failure, err))
            end
            obj.prEEGHeartbeat.counter = counter;

            % Map host write completion to TE time using this flip's clock
            % pair. Only the recording relay receives a matching text label.
            timestamp = flipTime + (sent - flipTimeLocal);
            logRelay = obj.EventRelays('log');
            if ~isempty(logRelay)
                logRelay.SendEvent(label, timestamp, 'sync_heartbeat');
            end
            reset = NaN;
            if isprop(relay, 'LastReset') && isstruct(relay.LastReset) && ...
                    isscalar(relay.LastReset) && isfield(relay.LastReset, 'complete_s')
                reset = relay.LastReset.complete_s;
            end
            obj.AddLog('source', 'tePresenter', 'topic', 'eeg_heartbeat', ...
                'timestamp', timestamp, 'data', label, 'eeg_code', code, ...
                'run_id', beat.runID, 'counter', counter, 'sequence_index', index, ...
                'preceding_flip_getsecs', flipTimeLocal, 'previous_event_getsecs', previous, ...
                'host_before_getsecs', before, 'write_complete_getsecs', sent, ...
                'reset_complete_getsecs', reset, 'gap_seconds', sent - previous, ...
                'send_duration_ms', (after - before) * 1000);
        end

        function initialiseRuntime(obj, varargin)
        % Configure PTB and prepare the presenter for a session.

            if obj.FullDebugOutput
                flag_verbosity = 6;
            else
                flag_verbosity = 0;
            end         
            Screen('Preference', 'Verbosity', flag_verbosity);
            % use PTB text plugin
            Screen('Preference','TextRenderer', 1);
            % init draw buffer
            obj.ClearDrawBuffer
            % init PTB buffer
            obj.prPTBBuffer = cell(obj.CONST_DEF_DRAW_BUFFER_SIZE, 1);
            obj.prPTBBufferIdx = 1;
            % load internal stimuli
            isChar = cellfun(@ischar, varargin);
            varargin_char = varargin(isChar);
            if ismember('infant', varargin_char)
                obj.loadInternalStim('infant')
            else
                obj.loadInternalStim('adult')
            end            
            % default monitor number to max screens - ensures laptop screen
            % is not chosen by default if a better alternative is available
            screens = Screen('Screens');
            obj.prMonitorNumber = max(screens);
            if max(screens) == 0
                % only one screen, force mono screen mode
                obj.prMonoScreenMode = true;
                obj.prPreviewInWindow = true;
            end
            % preview window is by default the first screen
            obj.prPreviewMonitorNumber = 0;
            % set resolution of mono screen preview to be screen res scaled
            % down (to ensure that the aspect ratio is correct)
            obj.calculateMonoScreenResolution
            
        % keyboards
            
            obj.InitialiseKeyboards
            
        % timing

            obj.prTimingBuffer = nan(obj.CONST_DEF_BUFFER_SIZE,...
                length(obj.CONST_TIMING_VARIABLES));
            obj.prTimingIdx = 1;
            
        % init eye tracking calibraiton point
        
            obj.ResetCalibPoint
            
        % init tracker
        
            obj.Tracker = teTracker;
            addlistener(obj.Tracker, 'ResumeSession', @obj.LoadFromTracker);
%             % init sounds
            InitializePsychSound;
            if IsLinux
%                 PsychPortAudio('EngineTunables', [], [], [], 0);
            end
%             obj.prSoundDevicePtr =...
%                 PsychPortAudio('Open', [], [], 1, 48000, 2);
            
            % init ET drift measurement grid
            obj.ETDriftGridSize = [12, 12];
            
            obj.AddLog('data', 'Task Engine ready',...
                'source', 'presenter', 'topic', 'housekeeping');   
            
        end
        
    end

    methods

        function Shutdown(obj)
            % A previous shutdown may have left this handle invalid. A later
            % presenter could now own the PTB windows in this MATLAB process.
            if isvalid(obj)
                teEcho('Task Engine shutting down...\n');
                % Restore process state even if a device or session save fails.
                restoreRuntime = onCleanup(@() obj.releaseRuntime());

                % close stim
                try
                    for s = 1:obj.Stim.Count
                        switch lower(obj.Stim(s).Type)
                            case 'image'
                            case 'movie'
                                if obj.Stim(s).Playing
                                    obj.StopStim(obj.Stim(s))
                                end
                                if obj.Stim(s).Prepared
                                    obj.CloseStim(obj.Stim(s))
                                end
        %                             obj.Echo('Closing %s...\n', obj.Stim.Keys{s})
        %                             Screen('CloseMovie', obj.Stim(s).MoviePtr);
        %                             obj.Stim(s).Close
        %                         end
                            case 'sound'
                            otherwise
                                warning('Closing stim type %s not yet implemented.',...
                                    obj.Stim(s).Type)
                        end
                    end
                catch ERR
                    switch ERR.identifier
                        case 'MATLAB:class:InvalidHandle'
                        otherwise
                            rethrow(ERR)
                    end
                end

                % stop animating
                if obj.prAnimating
                    obj.Animating = false;
                end

                % end session
                if obj.prSessionStarted
                    obj.EndSession
                end

                % close screen
                if obj.prWindowOpen
                    obj.CloseWindow
                end

                % delete log listener
                delete(obj.prLogListener)

                % stop eye tracker
                obj.EyeTracker.Disconnect
                delete(obj.EyeTracker)
    %             clear obj.EyeTracker

                % Release the collections. The presenter releases its log
                % buffer on deletion. The tracker can still hold the entries.
                delete(obj.Stim)
                delete(obj.Lists)
                delete(obj.Tasks)
                
                % delete lsl library
                obj.LSL_Library = [];

                clear restoreRuntime
                teEcho('Task Engine shut down.\n');
                delete(obj)
            end
        end

        function LoadFromTracker(obj, ~, ~, ~)
        % loads log and lists from the tracker, and replaces log and lists
        % currently in memory
            
            if ~obj.Tracker.Valid
                error('Cannot load list from a tracker in an invalid state.')
            end
            
            % load lists and log from the tracker we're resuming from
            obj.Lists = obj.Tracker.Lists;
            obj.prLog = obj.Tracker.Log;
            obj.prLogIdx = size(obj.prLog, 1) + 1;
            
            % pull eye tracking data from tracker (if available) and pass
            % to the eye tracking class to store it in the buffer
            if ~isempty(obj.Tracker.prPreviousSessionEyeTracking)
                et = obj.Tracker.prPreviousSessionEyeTracking;
                if isa(et, 'uint8')
                    et = getArrayFromByteStream(et);
                end
                if isa(et.eyetracker, 'uint8')
                    et.eyetracker = getArrayFromByteStream(et.eyetracker);
                end
                obj.EyeTracker.ReceiveGazeFromResumedSession(...
                    et.eyetracker.Buffer);
            end
            
            % flush buffers to ensure enough log buffer headroom
            obj.FlushBuffer
            
        end
        
        % layers 
        function InitialiseLayers(obj)
            obj.prLayerCurrentZ = 1;
            
%             obj.prLayers = teCollection('hstruct');
            obj.prLayers = teLayers;
            
            % get size of monitor and drawing pane, in pixels
            [dw, dh] = teWidthHeightFromRect([0, 0, obj.Resolution]);
            switch obj.WindowMode
                case {'fullscreen', 'monoscreenmode'}
                    [mw, mh] = teWidthHeightFromRect(Screen('Rect', obj.MonitorNumber));
                case 'borderless'
                    mh = dh;
                    mw = dw;
            end
            
            % timing size
            tw = obj.CONST_TIMING_PREVIEW_W;
            th = obj.CONST_TIMING_PREVIEW_H;
            
            % et face size
            fw = 874;
            fh = 1154;
            
            %                 name              w   h   draw on window                  draw on preview             % z-pos     % bgcol             % position              % schematic-choice        
            obj.CreateLayer('preview',          mw, mh, obj.DrawPreviewOnMainWindow,    true,                       [],         [],                 [],                     'preview')
            obj.CreateLayer('task_details',     mw, mh, false,                          true,                       [],         [],                 [],                     'preview')              
            obj.CreateLayer('et_face',          fw, fh, obj.DrawETFaceOnMainWindow,     false,                      [],         [],                 [],                     'preview')
            obj.CreateLayer('et_calib_point',   mw, mh, false,                          false,                      [],         [],                 [],                     'main')
            obj.CreateLayer('et_aois',          dw, dh, obj.DrawGazeOnMainWindow,       obj.DrawAOIsOnPreview,      [],         [],                 [],                     'preview')
            obj.CreateLayer('et_gaze',          mw, mh, obj.DrawGazeOnMainWindow,       obj.DrawGazeOnPreview,      [],         [],                 [],                     'preview')
            obj.CreateLayer('et_calib',         mw, mh, obj.DrawCalibOnMainWindow,      obj.DrawCalibOnPreview,     [],         [],                 [],                     'preview')
            obj.CreateLayer('timing',           tw, th, false,                          obj.DrawTimingOnPreview,    [],         [],                 'bottomright',          'preview')
            obj.CreateLayer('light_patch',      mw, mh, obj.LightPatchEnabled,          obj.LightPatchEnabled,      [],         [],                 [],                     'main')
            obj.CreateLayer('screenflash',      mw, mh, false,                          false,                      [],         [],                 [],                     'main')          
            obj.CreateLayer('logo',             mw, mh, true,                           true,                       [],         obj.COL_TE_PURPLE,  [],                     'main')          
            obj.CreateLayer('tasks',            dw, dh, true,                           true,                       [],         [],                 [],                     'main')
            obj.CreateLayer('previewschema',    mw, mh, false,                          true,                       [],         [],                 [],                     'preview')

            % store texture ptr of the 'tasks' layer 
            obj.TaskLayerPtr = obj.prLayers('tasks').ptr;
            
        end
        
        function CreateLayer(obj, name, w, h, drawOnWindow,...
            drawOnPreview, z, bgcol, posPreset, schematicChoice)
            
            if ~obj.prWindowOpen
                error('A window must be open to create a layer.')
            end
            
            % defaults
            
                % default width and height is full screen
                res_monitor = Screen('Rect', obj.MonitorNumber);
                if ~exist('w', 'var') || isempty(w)
                    w = res_monitor(3);
                end
                if ~exist('h', 'var') || isempty(h)
                    h = res_monitor(4);
                end

                % by default, draw to both main window and preview
                if ~exist('drawOnWindow', 'var') || isempty(drawOnWindow)
                    drawOnWindow = true;
                end
                if ~exist('drawOnPreview', 'var') || isempty(drawOnPreview)
                    drawOnWindow = true;
                end

                % default z pos is on top of last layer
                if ~exist('z', 'var') || isempty(z)
                    z = obj.prLayerCurrentZ;
                    obj.prLayerCurrentZ = obj.prLayerCurrentZ + 1;
                else
                    % if z has been specified, and it is the same as currentz,
                    % increment currentz so we don't overwrite this layer next
                    % time one is created
                    if z == obj.prLayerCurrentZ
                        obj.prLayerCurrentZ = z + 1;
                    end
                end

                % default BG colour is black/transparent
                if ~exist('bgcol', 'var') || isempty(bgcol)
                    bgcol = [0, 0, 0, 0];
                end

                % default position is centred
                if ~exist('posPreset', 'var') || isempty(posPreset)
                    posPreset = 'centre';
                end
                
                % schematic choice is empty
                if ~exist('schematicChoice', 'var')
                    schematicChoice = [];
                end
                
            % create struct
            s = hstruct;
            s.w = w;
            s.h = h;
            s.drawOnWindow = drawOnWindow;
            s.drawOnPreview = drawOnPreview;
            s.z = z;
            s.posPreset = posPreset;
            s.schematicChoice = schematicChoice;
            
            % if using schematic PreviewDrawMode, then any textures
            % (offscreen windows) are attached to the preview window, not
            % the main window
            if isequal(obj.PreviewDrawMode, 'schematic') &&...
                    isequal(schematicChoice, 'preview')
                contextPtr = obj.prPreviewPtr;
            else
                contextPtr = obj.prWindowPtr;
            end
            
            % create PTB offscreen window
            s.ptr = Screen('OpenOffscreenWindow',...
                contextPtr, bgcol, [0, 0, w, h], [], [], obj.CONST_MULTISAMPLE);
             
            % enable alpha blending for texture and set font
            Screen('BlendFunction', s.ptr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
                obj.CONST_ALPHA_BLEND_FACTOR_DEST);         
            
            % add
            try
                obj.prLayers(name) = s;
            catch ERR
                % don't need this PTB offscreen window now, so close it
                Screen('Close', s.ptr)
                switch ERR.message
                    case 'Keys must be unique.'
                        error('Layer name %s already exists - cannot create a new layer with this name.',...
                            name)
                    otherwise
                        rethrow(ERR)
                end
            end
            
        end
        
        function ClearLayer(obj, varargin)
            num = length(varargin);
            cellfun(@(x) obj.ClearTexture(obj.prLayers(x).ptr),...
                varargin);
%             obj.ClearTexture(obj.prLayers(name).ptr);
        end
        
        function UpdateLayerVisibility(obj, layer, location, val)
            if isempty(obj.prLayers), return, end
            res = obj.prLayers(layer);
            if isempty(res)
                error('No layer named %s found.', layer)
            end
            switch location
                case 'mainWindow'
                    fld = 'drawOnWindow';
                case 'preview'
                    fld = 'drawOnPreview';
                otherwise 
                    error('Location must be ''mainWindow'' or ''preview''.')
            end
            obj.prLayers(layer).(fld) = val;
        end
        
        % drawing
        
        function DrawStim(obj, stimName, rect, angle, alpha, immediate)
            
            % check input args
            if nargin == 1 || isempty(stimName)
                % no stim supplied
                error('Must supply a stimulus name.')
            elseif isa(stimName, 'teStim')
                % object was passed
                stim = stimName;
            elseif ischar(stimName)
                % name was passed - look up stim
                stim = obj.Stim(stimName);
                if isempty(stim)
                    error('Stimulus name %s not found.', stimName)
                end                
            else
                % incorrect argument type
                error('Stimulus name must be char.')
            end
            
            % if not rect supplied, default to full screen and set flag to
            % adjust for screen aspect ratio (later on)
            if nargin <= 2 || isempty(rect)
                rect = [0, 0, obj.DrawingSize];
                adjustForAR = true;
            else
                adjustForAR = false;
            end
            
            % default angle = 0 (no rotation)
            if nargin <= 3 || isempty(angle) || isnan(angle)
                angle = 0;
            end
            
            % default alpha = totaly opqaue
            if nargin <= 4 || isempty(alpha)
                alpha = 255;
            end
            
            % default is to send to draw buffer, but for some layering
            % operations (e.g. text over images), we may want to control
            % the order of drawing more precisely, in which case the
            % immediate input arg bypasses the stim buffer and draws
            % immediately
            if nargin <= 5 || isempty(immediate)
                immediate = false;
            end
            
            % check window open
            if ~obj.WindowOpen
                error('Window not open.')
            end
            
            % check type of stim
            if ~stim.isMovie && ~stim.isImage
                error('Only IMAGE or MOVIE stimuli can be drawn.')
            end
            
            % check if prepared
            if ~stim.isPrepared
%                 fprintf('Prepared stim %s\n', stim.Filename);
                obj.PrepareStim(stim);
            end
            
            % check for valid texture ptr
            if stim.TexturePtr < 1 || isnan(stim.TexturePtr)
                error('Tried to draw an invalid texture!')
            end
            
            % adjust for aspect ratio if drawing fullscreen
            if adjustForAR
                
                % get aspect ratio of stim and screen                
                ar_stim = stim.AspectRatio;
                ar_screen = obj.DrawingAspectRatio;
                
                % set width and height to both needed
                w = [];
                h = [];
                
                % clamp either width or height based upon comparison of
                % screen and stim aspect ratios. If the stim aspect ratio
                % is greater than the screen (i.e. it is wider) then we
                % clamp the width, otherwise (i.e. is it narrower) then we
                % clamp the height
                if ar_stim > ar_screen
                    % clamp width
                    w = obj.DrawingSize(1);
                    
                elseif ar_stim < ar_screen
                    % clamp height
                    h = obj.DrawingSize(2);
                    
                elseif ar_stim == ar_screen
                    % aspect ratio of stim matches exactly the aspect ratio
                    % of the screen, so set the width and height to that of
                    % the screen
                    w = obj.DrawingSize(1);
                    h = obj.DrawingSize(2);
                end
                
                % now look for missing width or height. If found, use the
                % stim aspect ratio to calculate the appropriate value,
                % based upon the dimension that is present
                if isempty(w) && ~isempty(h)
                    % height is clamped, calculate width
                    w = h * ar_stim;
                    
                elseif isempty(h) && ~isempty(w)
                    % width is clamped, calculate height
                    h = w / ar_stim;
                    
                elseif isempty(w) && isempty(h)
                    % both width and height are empty. This shouldn't
                    % happen so throw and error
                    error('Both dimensions (width AND height) missing whilst trying to size against aspect ratio.')
                end
                    
                % build a rect from the width and height, then centre it
                % within the drawing pane (essentially putting black
                % borders around it)
                rect_stim = [0, 0, w, h];
                rect_screen = [0, 0, obj.DrawingSize];
                rect = teCentreRect(rect_stim, rect_screen);
                    
            end
            
            % convert rect from cm to px
            rectPx = obj.ScaleRect(rect, 'cm2px');
            
            % draw
            if immediate
                % draw now
                Screen('DrawTexture', obj.ptr, stim.TexturePtr,...
                    [], rectPx, angle, [], alpha);
                % if using schematic preview drawing, also draw to preview
                if obj.prDoSchematic &&...
                        ~isempty(stim.PreviewTexturePtr)
                    Screen('DrawTexture', obj.prLayers('preview'),...
                        stim.PreviewTexturePtr, [], rectPx, angle, [], alpha);
                    % todo - support drawing schematics to preview in
                    % immediate mode
                end
            else 
                % add to draw buffer
                obj.prDrawBufferStim{obj.prDrawBufferIdx} = stim;
                obj.prDrawBuffer(obj.prDrawBufferIdx, :) =...
                    [stim.TexturePtr, rectPx, angle, alpha, stim.PreviewTexturePtr];
                obj.prDrawBufferIdx = obj.prDrawBufferIdx + 1;
            end
        end

        function StartMetal(obj, folder)
        % Experimental external display on the M1 Pro. PTB retains all
        % drawing, media and preview resources. Start before timing a task.
            assert(obj.prWindowOpen && ~obj.MetalActive && isempty(obj.PresentationClock))
            assert(ismac && obj.MonitorNumber == 1 && ~obj.MonoScreenMode && ...
                isequal(Screen('Rect', obj.prWindowPtr), [0 0 3440 1440]) && ...
                abs(Screen('NominalFrameRate', 1) - 100) < .2, ...
                'This experiment requires the 3440 x 1440 external screen at 100 Hz.')
            assert(~isfolder(folder), 'Supply a new Metal recording folder.')
            mkdir(folder)
            teMetal('live', char(folder))
            obj.MetalActive = true;
        end

        function CancelFrameEvents(obj)
        % Explicitly abandon markers if the task decides not to show a frame.
            obj.prFrameEvents = {};
        end

        function frame = CaptureFrame(obj, white)
        % Store a static composite for the next PlaySequence call.
        % The optional flag sets the light sensor square for this image.
            if nargin < 2, white = false; end
            validateattributes(white,{'logical'},{'scalar'})
            assert(obj.MetalActive && ~obj.prPlaying && ~obj.LightPatchStatus)
            assert(~white || obj.LightPatchEnabled,'Enable the light patch before capturing it.')
            assert(~obj.DrawGazeOnMainWindow && ~obj.DrawETFaceOnMainWindow, ...
                'A captured sequence cannot include a changing gaze overlay.')
            frame = numel(obj.prFrames)+1;
            assert(frame<=8,'A sequence supports up to eight distinct composites.')
            image.stim = obj.prDrawBufferStim(1:obj.prDrawBufferIdx-1);
            assert(~any(cellfun(@(s) s.isMovie,image.stim)),'Use static stimuli for sequences.')
            image.white = white;
            if obj.LightPatchEnabled
                obj.prLayers('light_patch').drawOnWindow = true;
                obj.prLayers('light_patch').drawOnPreview = true;
            end
            resetPatch = onCleanup(@() obj.resetCapturePatch());
            obj.prLightPatchStatus = white;
            obj.Draw(false)
            obj.CompositeMainWindow
            obj.captureMetalFrame(frame)
            image.preview = Screen('OpenOffscreenWindow',obj.prWindowPtr,[],Screen('Rect',obj.ptr));
            obj.prFrames{frame} = image;
            Screen('DrawTexture',image.preview,obj.ptr)
            obj.prDrawBufferIdx = 1;
            clear resetPatch
            obj.DrawBackColour
        end

        function [onset, offset, times, slots] = PlaySequence(obj, sequence)
        % Present captured images while MATLAB continues input and preview.
        % Times use the TE clock. Offset is the first presentation of the
        % last slot, so append a blank to time the end of a stimulus.
            assert(~obj.prPlaying,'A sequence is already playing.')
            cleanup = onCleanup(@() obj.finishSequence());
            pending = obj.prFrameEvents;
            obj.CancelFrameEvents()
            if isnumeric(sequence), sequence = teSequence(sequence); end
            assert(isa(sequence,'teSequence') && isscalar(sequence))
            assert(obj.MetalActive && all(sequence.Frames<=numel(obj.prFrames)), ...
                'Capture the sequence images in this Metal window first.')
            assert(obj.prDrawBufferIdx==1 && ~obj.LightPatchStatus)
            assert(isempty(obj.prPreviewPtr) || strcmp(obj.PreviewFlipMode,'immediate'), ...
                'Use the immediate preview for queued presentation.')
            assert(isempty(obj.PresentationClock) || ~obj.PresentationClock.Active)
            assert(isempty(obj.prEEGHeartbeat) || obj.EEGHeartbeatSuppressed, ...
                'An active heartbeat requires individual display calls.')

            % Map multi-refresh epochs to their first actual presentation.
            % Single-slot events are never carried forward to a different slot.
            frames = sequence.Frames;
            epoch = sequence.Epoch;
            n = numel(frames);
            items = sequence.Events;
            items{1} = [pending items{1}];
            required = find(~cellfun(@isempty,items));
            routes = cell(1,n);
            serial = zeros(0,n);
            for k = required
                [routes{k}, bytes] = obj.prepareFrameEvents(items{k});
                if ~isempty(bytes), serial(1:numel(bytes),k) = bytes; end
            end

            times = nan(n,1);
            slots = nan(n,1);
            sent = false(1,n);
            count = 0;
            offset = NaN;
            nextPoll = 0;
            nextPreview = 0;
            deadline = GetSecs + n/100 + 5;
            obj.prPlaying = true;
            teMetal('play',frames,double(sequence.PhaseLocked),epoch,serial)
            while count<n
                [rows,~] = teMetal('poll');
                for j = 1:size(rows,1)
                    row = rows(j,:);
                    count = count+1;
                    slot = min(n,row(9));
                    assert(row(8) && row(6)>0 && row(2)==frames(slot), ...
                        'teSequence:Confirmation','Missing or mismatched presentation.')
                    if count>1
                        assert(row(6)>previous && row(9)>slots(count-1), ...
                            'teSequence:Confirmation','Out-of-order presentation.')
                    end
                    previous = row(6);
                    when = teGetSecs(previous);
                    times(count) = when;
                    slots(count) = row(9);
                    image = obj.prFrames{row(2)};
                    group = epoch(slot);
                    if ~sent(group) && ~isempty(routes{group})
                        obj.dispatchFrameEvents(routes{group},when,row(1)-count+group)
                        sent(group) = true;
                    end
                    if slot==n && isnan(offset), offset = when; end
                    obj.LogMetalFrame(row,when,count==1,image.white,numel(image.stim),image.stim)
                end

                now = GetSecs;
                if now>=nextPoll
                    obj.KeyUpdate
                    if obj.ExitTrialNow || obj.KeyPressed(obj.KB_MOVEON)
                        error('teSequence:Aborted','Operator interrupted the sequence.')
                    end
                    if obj.EyeTracker.Valid, obj.EyeTracker.Update, end
                    nextPoll = now+.005;
                end
                % Even an uncapped preview needs at most one update per
                % new confirmation. Empty polls must not repaint the laptop.
                if ~isempty(rows) && now>=nextPreview && ~isempty(obj.prPreviewPtr)
                    Screen('DrawTexture',obj.ptr,image.preview)
                    obj.PreviewMetalFrame(image.white)
                    nextPreview = now+1/obj.PreviewMaxFPS;
                end
                assert(now<deadline,'teSequence:Timeout','Timed out waiting for Metal.')
                if isempty(rows), WaitSecs('YieldSecs',.0005); end
            end
            obj.prPlaying = false;
            obj.DrawBackColour
            onset = times(1);
            missed = required(~sent(required));
            if ~isempty(missed)
                error('teSequence:MissedMarker','No presentation for marker slots %s.',mat2str(missed))
            end
        end

        function StageMetalFrame(obj, image, white)
        % Retain a static TE composite for a queued optical test. Preparing
        % an image does not count as showing it or mark it as drawn.
            assert(obj.MetalActive && obj.LightPatchEnabled && ~obj.LightPatchStatus)
            assert(~obj.DrawGazeOnMainWindow && ~obj.DrawETFaceOnMainWindow)
            obj.prLayers('light_patch').drawOnWindow = true;
            obj.prLayers('light_patch').drawOnPreview = true;
            obj.prLightPatchStatus = white;
            obj.Draw(false)
            obj.CompositeMainWindow
            obj.captureMetalFrame(image)
            obj.prDrawBufferIdx = 1;
            obj.prLightPatchStatus = false;
            obj.DrawBackColour
        end

        function PreviewMetalFrame(obj, white)
        % Draw a fresh preview of the most recently confirmed image.
            assert(obj.MetalActive && strcmp(obj.PreviewFlipMode,'immediate'))
            obj.prLightPatchStatus = white;
            obj.Draw(false)
            obj.UpdatePreview
            obj.CompositePreviewWindow
            Screen('Flip', obj.prPreviewPtr, 0, 0, 2);
            obj.prDrawBufferIdx = 1;
            obj.prLightPatchStatus = false;
            obj.DrawBackColour
        end

        function LogMetalFrame(obj, row, flipTime, first, white, visible, stim)
        % A queued frame has native timestamps but no PTB flip or poll.
        % Leave unrelated fields missing in the presentation clock.
            clock = obj.PresentationClock;
            if iscell(stim)
                for k = 1:numel(stim), stim{k}.DrawnTimestamp = flipTime; end
            elseif visible
                stim.DrawnTimestamp = flipTime;
            end
            if isempty(clock), return, end
            assert(obj.MetalActive && ~clock.Active)
            values = nan(1,29);
            values([1 2 5 6 7 8]) = [row(3) row(5) row(6) row(6) flipTime row(7)];
            values([13 14 15 20 21]) = [0 white visible obj.Animating first];
            clock.Record(obj.prCurrentTask, obj.prCurrentTrialGUID, values)
        end

        function StartTiming(obj, hz, file, displayID)
        % Record all presentation calls, including those outside animation.
        % Choose the intended display rate and a new output file per run.
            assert(obj.prWindowOpen && isempty(obj.PresentationClock), ...
                'Open the window and finish any previous recording first.')
            if nargin < 4, displayID = []; end
            obj.confirmMetalFrame()
            setup.monitor = obj.MonitorNumber;
            if obj.MetalActive
                assert(hz == 100 && isequal(displayID, 2))
                setup.backend = 'Metal live';
                setup.metalAsync = obj.MetalAsync;
            end
            setup.resolution = Screen('Resolution', obj.MonitorNumber);
            setup.ptbInterval = obj.TargetFrameTime;
            setup.nominalHz = Screen('NominalFrameRate', obj.MonitorNumber);
            setup.window = Screen('Rect', obj.prWindowPtr);
            setup.previewMonitor = obj.PreviewMonitorNumber;
            setup.previewMaxFPS = obj.PreviewMaxFPS;
            setup.skipSyncTests = Screen('Preference', 'SkipSyncTests');
            setup.preview = obj.PreviewFlipMode;
            setup.matlab = version;
            setup.ptb = PsychtoolboxVersion;
            [setup.localSecs, setup.wallSecs] = GetSecs('AllClocks');
            timing = tePresentationClock(hz, file, setup);
            timing.StartDisplayLink(displayID)
            obj.PresentationClock = timing;
        end

        function StopTiming(obj)
        % Save independently of tracker files. Safe after a prior EndSession.
            obj.confirmMetalFrame()
            timing = obj.PresentationClock;
            if isempty(timing), return, end
            timing.Save()
            obj.PresentationClock = [];
            % Reporting must not jeopardise tracker cleanup or the raw MAT file.
            try
                if timing.Count > 0 && ~isempty(timing.OutputFile)
                    report = teTimingReport(timing.OutputFile);
                    [folder,name] = fileparts(timing.OutputFile);
                    file = fullfile(folder,[name '_summary.csv']);
                    assert(~isfile(file),'Report already exists at %s.',file)
                    writetable(report,file)
                    fprintf('Timing report %s. %d slow rows (%d half-rate), %d flicker warnings.\n', ...
                        file, nnz(report.SustainedSlow), nnz(report.SustainedHalfRate), nnz(report.RateWarning))
                end
            catch reportError
                warning('teTiming:Report','Could not summarise %s. %s', ...
                    timing.OutputFile,reportError.message)
            end
        end

        function [flipTime, flipTimeLocal] = RefreshDisplay(obj, varargin)
        % Metal normally returns a predicted onset in both time bases.
        % Request 'confirmed' to wait for the current presentation.
            assert(~obj.prPlaying,'Use the sequence preview during playback.')
            pending = obj.prFrameEvents;
            if ~isempty(pending)
                obj.CancelFrameEvents()
                [routes, bytes] = obj.prepareFrameEvents(pending);
            end
            if ~isempty(obj.prFrames), obj.clearFrames(), end
            
            if ~obj.prWindowOpen
                error('Window must be open.')
            end
            
            % Keep the two displays on the same monotonic PTB clock. These
            % are CPU call boundaries, not measurements of GPU execution.
            entry = GetSecs;

            % housekeeping

                % check for input flags
                doKeyUpdate = ~ismember('noKeyUpdate', varargin);
                doCalibPointUpdate = ~ismember('noCalibPointUpdate', varargin);
                goFast = ismember('gofast', lower(varargin));

                % Outside animation, always show single updates such as
                % prompts. During animation drop the whole preview update
                % if it is too early, without delaying the main display.
                previewDue = ~obj.prAnimating || obj.prFirstTimingFrame || ...
                    entry - obj.prLastPreviewRequest >= 1 / obj.PreviewMaxFPS;
                flipPreview = previewDue && ~ismember('noPreviewFlip', varargin);
                previewSyncLevel = nan;
                drawPreview = flipPreview && ~goFast && ...
                    ~ismember('noPreviewDraw', varargin);

                % record onset of frame
                tm = nan(1, length(obj.CONST_TIMING_VARIABLES));
                previewStart = nan;
                previewComposite = nan;
                previewSubmit = nan;
                previewSubmitted = nan;
                previewWait = nan;
                previewReturned = nan;
                previewVBL = nan;
                previewStim = nan;
                previewEnd = nan;
                previewMissed = nan;
                previewBeampos = nan;
                tm(1) = teGetSecs(entry) * 1000;

                timing = obj.PresentationClock;
                scheduled = ~isempty(timing) && timing.Active;
                target = nan;
                when = 0;
                if scheduled
                    [target, when] = timing.NextFlip();
                end
                % Suppress optional drawing early and check again after input.
                budgetSkipped = scheduled && flipPreview && ...
                    ~timing.PreviewFits(entry, target);
                if budgetSkipped
                    drawPreview = false;
                    flipPreview = false;
                end
                sample = nan;
                if ~isempty(timing) && isa(obj.EyeTracker, 'teEyeTracker_replay')
                    sample = obj.EyeTracker.LatestSampleTE();
                end

                % check for in-progress async flip
                if obj.MetalActive
                    assert(~scheduled, 'PTB flip scheduling cannot control Metal.')
                else
                    Screen('AsyncFlipEnd', obj.prWindowPtr);
                end

                % if light patch has been on for longer than LightPathAutoOff
                % then set it to off
                if obj.LightPatchStatus
                    if isnan(obj.prPatchFlips)
                        expired = teGetSecs - obj.prLightPatchOnset > obj.LightPatchAutoOff;
                    else
                        expired = obj.prPatchFlips == 0;
                    end
                    if expired
                        obj.prLightPatchStatus = false;
                    end
                end                         
            
            % draw buffer and flip screen
            
                % Save the state actually sent to Draw, after the patch
                % timeout check but before clearing the stimulus buffer.
                bufferedStimuli = obj.prDrawBufferIdx - 1;
                lightPatchWhite = obj.LightPatchStatus;
                drawStart = GetSecs;
                if scheduled && ~drawPreview
                    obj.Draw(false)
                else
                    obj.Draw
                end
                compositeStart = GetSecs;
                obj.CompositeMainWindow
                submit = GetSecs;
                tm(2) = tm(1) + (submit - entry) * 1000;
                frameID = 0;
                % Buffered markers and heartbeats require this frame's
                % confirmation before dispatch. Never issue them on a guess.
                ahead = obj.MetalActive && obj.MetalAsync && isempty(pending) && ...
                    isempty(obj.prEEGHeartbeat) && ~ismember('confirmed',varargin);
                if ahead
                    obj.captureMetalFrame(0)
                elseif obj.MetalActive
                    obj.captureMetalFrame(1)
                    if ~isempty(pending) && ~isempty(bytes)
                        teMetal('play',1,0,1,bytes)
                    else
                        teMetal('play', 1)
                    end
                else
                    Screen('AsyncFlipBegin', obj.prWindowPtr, when, [], 0);
                end
                submitted = GetSecs;
            
            % capture screen
            
                if obj.prRecordScreen && obj.prCaptureStarted
                    Screen('DrawTexture', obj.prCaptureTexturePtr, obj.ptr,...
                        [0, 0, obj.Resolution], [0, 0, obj.prCaptureRes]);
                    Screen('AddFrameToMovie', obj.prCaptureTexturePtr);
                end      
                tm(3) = teGetSecs * 1000;            
            
            % update stimuli
            
                obj.UpdateStimuli
                tm(4) = teGetSecs * 1000;
            
            % housekeeping
            
                tm(5) =  teGetSecs * 1000;
            
            % keyboard
            
                if doKeyUpdate, obj.KeyUpdate, end
                tm(6) =  teGetSecs * 1000;
            
            % eye tracker
            
                if ~goFast
                    skipOverlay = scheduled && ~obj.DrawGazeOnMainWindow && ...
                        ~obj.DrawETFaceOnMainWindow && ...
                        (~drawPreview || ~timing.PreviewFits(GetSecs, target));
                    if skipOverlay
                        if obj.EyeTracker.Valid
                            obj.EyeTracker.Update
                        end
                    else
                        obj.UpdateEyeTracker
                    end
                end
                tm(7) =  teGetSecs * 1000;
                pollEnd = nan;
                delivered = nan;
                if ~goFast && ~isempty(timing) && obj.EyeTracker.Valid
                    pollEnd = GetSecs;
                    if isa(obj.EyeTracker, 'teEyeTracker_replay')
                        delivered = obj.EyeTracker.LatestSampleTE();
                    end
                end
                budgetSkipped = budgetSkipped || (scheduled && flipPreview && ...
                    ~timing.PreviewFits(GetSecs, target));
                if budgetSkipped
                    drawPreview = false;
                    flipPreview = false;
                end
            
            % draw preview
            
                if drawPreview

                    previewStart = GetSecs;
                    obj.UpdatePreview
                    previewComposite = GetSecs;
                    obj.CompositePreviewWindow

                end

                if flipPreview

                    previewSubmit = GetSecs;
                    switch obj.PreviewFlipMode

                        case 'blocking'
                            previewSyncLevel = 0;
                            Screen('AsyncFlipBegin', obj.prPreviewPtr, 0, [], 0);

                        case 'queued'
                            previewSyncLevel = 1;

                        case 'immediate'
                            previewSyncLevel = 2;

                    end

                    % Never leave a preview AsyncFlip pending across frames.
                    % PTB's non-waiting Flip modes have no usable onset
                    % timestamp. Log the call duration and leave onset NaN.
                    if previewSyncLevel > 0
                        Screen('Flip', obj.prPreviewPtr, 0, 0, previewSyncLevel);
                    end
                    previewSubmitted = GetSecs;
                    obj.prLastPreviewRequest = entry;

                end
                tm(8) = teGetSecs * 1000;

            % PTB returns three timestamps followed by signed deadline
            % error (seconds) and beam position. Only convert timestamps.

                mainWait = GetSecs;
                if obj.MetalActive
                    % The new capture is already in flight while we collect
                    % its predecessor. A stale clock forces a confirmed return.
                    obj.confirmMetalFrame()
                    stimOnset = nan;
                    if ahead
                        [stimOnset,frameID] = teMetal('predict');
                    end
                    if isfinite(stimOnset)
                        obj.prPendingMetalID = frameID;
                    else
                        stimOnset = teMetal('wait');
                    end
                    vbl = stimOnset;
                    flipEnd = GetSecs;
                else
                    [vbl, stimOnset, flipEnd, tm(14), tm(13)] = ...
                        Screen('AsyncFlipEnd', obj.prWindowPtr);
                end
                mainReturned = GetSecs;
                if lightPatchWhite && obj.prPatchFlips > 0
                    obj.prPatchFlips = obj.prPatchFlips - 1;
                end
                flipTimeLocal = vbl;
                tm(9:11) = teGetSecs([vbl, stimOnset, flipEnd]);
                flipTime = tm(9);
                if obj.prPendingMetalID>0, obj.prPendingReturn = flipTime; end
                if ~isempty(pending)
                    assert(isfinite(stimOnset) && stimOnset>0 && vbl>0, ...
                        'tePresenter:Unconfirmed','No confirmed participant frame for event.')
                    obj.dispatchFrameEvents(routes,flipTime,0)
                end

                % give timestamps to stim in the draw buffer
                if obj.prDrawBufferIdx > 1
                    for s = 1:obj.prDrawBufferIdx - 1
                        obj.prDrawBufferStim{s}.DrawnTimestamp = tm(9);
                        % if this was a movie, log a frame time
                        if obj.prDrawBufferStim{s}.isMovie &&...
                                obj.prDrawBufferStim{s}.gotNewFrame

                            movFrameTimeLog.timestamp   = tm(9);
                            movFrameTimeLog.source      = obj.prDrawBufferStim{s}.Name;
                            movFrameTimeLog.topic       = 'movie_frame_time';
                            movFrameTimeLog.movieTime   =...
                                obj.prDrawBufferStim{s}.CurrentTime;
                            obj.AddLog(movFrameTimeLog);

                        end
                    end
                    % clear buffer
                    obj.prDrawBufferIdx = 1;
                end                    
            
            % A slow preview can delay submission of the NEXT frame.
            % Keep the wait and its outcome on the row that incurred it.
            if previewSyncLevel == 0

                previewWait = GetSecs;
                [previewVBL, previewStim, previewEnd, previewMissed, previewBeampos] = ...
                    Screen('AsyncFlipEnd', obj.prPreviewPtr);
                previewReturned = GetSecs;

            end
            if obj.prDoSchematic
%                 Screen('FillRect', obj.prPreviewPtr);
                obj.ClearLayer('preview')
            end
            
            % clear main window and preview
            
                if obj.EnableWindowCopy
                    % copy current screen contents to texture 
                    Screen('CopyWindow', obj.ptr, obj.CurrentDrawing);
                end
            
                % if using window limits, draw the window limit drawing pane to
                % the main window
                if obj.prWindowLimitEnabled 
                    Screen('FillRect', obj.prWindowPtr,...
                        obj.WindowLimitBorderColour);
                    Screen('FillRect', obj.prPreviewPtr,...
                        obj.WindowLimitBorderColour);                    
                end    
                
                % clear drawing pane
                Screen('FillRect', obj.ptr, obj.prBackColour);
                if obj.prSessionStarted && ~isempty(obj.prEEGHeartbeat) && ...
                        ~obj.EEGHeartbeatSuppressed
                    obj.sendEEGHeartbeatAfterFlip(flipTimeLocal, flipTime)
                end
                finished = GetSecs;

            if scheduled && isfinite(previewSubmitted)
                costStart = previewStart;
                if isnan(costStart), costStart = previewSubmit; end
                timing.ObservePreview(previewSubmitted - costStart)
            end
            % This record includes isolated flips without changing TimingData.
            if ~isempty(timing)
                timing.Record(obj.prCurrentTask, obj.prCurrentTrialGUID, ...
                    [entry, submit, submitted, target, vbl, stimOnset, flipTime, ...
                    finished, previewStart, previewSubmit, previewSubmitted, ...
                    previewReturned, budgetSkipped, lightPatchWhite, ...
                    bufferedStimuli, sample, pollEnd, when, tm(14), ...
                    obj.prAnimating, obj.prAnimating && obj.prFirstTimingFrame, ...
                    delivered, drawStart, compositeStart, mainWait, mainReturned, ...
                    previewWait, flipEnd, tm(13)],frameID,obj.prPendingMetalID>0);
            end

            % Keep the original table layout for existing experiments.
            % A pause between animations is not a dropped frame.
            if obj.prAnimating

                tm(9:11) = tm(9:11) * 1000;
                firstInBlock = obj.prFirstTimingFrame || obj.prTimingIdx == 1;
                if ~firstInBlock

                    lastStim = obj.prTimingBuffer(obj.prTimingIdx - 1, 29);
                    tm(12) = (stimOnset - lastStim) * 1000;

                end
                obj.prFirstTimingFrame = false;
                tm(15:end) = [entry, drawStart, compositeStart, submit,...
                    submitted, previewStart, previewComposite, previewSubmit,...
                    previewSubmitted, mainReturned, previewWait, previewReturned,...
                    finished, vbl, stimOnset, flipEnd, previewVBL, previewStim,...
                    previewEnd, previewMissed, previewBeampos, firstInBlock,...
                    mainWait, previewSyncLevel, bufferedStimuli, lightPatchWhite];
                obj.prTimingBuffer(obj.prTimingIdx, :) = tm;
                if obj.prPendingMetalID>0, obj.prPendingTimingRow = obj.prTimingIdx; end
                obj.prTimingIdx = obj.prTimingIdx + 1;
                curSize = size(obj.prTimingBuffer, 1);
                if obj.prTimingIdx > curSize
                    newSize = curSize + obj.CONST_DEF_BUFFER_SIZE;
                    obj.prTimingBuffer(newSize, 1) = nan;
                    obj.AddLog(...
                        'source', 'presenter', 'topic', 'buffering', 'data',...
                        sprintf('Buffer Timing increased to %d', newSize));
                end
            end

        end

        function Draw(obj, showTiming)
            
        % stimulus drawing
            
            % process draw buffer - here we loop through each of the
            % textures that have been added to the draw buffer since the
            % last refresh. We reshape the data to fit PTB format, then
            % execute one DrawTextures commands, drawing all textures at
            % once
            if obj.prDrawBufferIdx > 1
                buf = obj.prDrawBuffer(1:obj.prDrawBufferIdx - 1, :);
                buf_stim = obj.prDrawBufferStim(1:obj.prDrawBufferIdx - 1, :);
                % todo - detect and avoid impossible rect values (or should
                % we catch them when the buffer is added to?)
                if obj.EnableFastDrawBuffer
                
                    % reshape
                    texPtr      = buf(:, 1)';
                    texPtrPrev  = buf(:, 8');
                    rect_preview= buf(:, 2:5)';
                    angle       = buf(:, 6)';
                    alpha       = buf(:, 7)';
                    % draw
                    Screen('DrawTextures', obj.ptr, texPtr, [], rect_preview,...
                        angle, [], alpha);
                    
                    % if using schematic preview drawing, also draw to
                    % preview layer
                    if obj.prDoSchematic && ~all(isempty(texPtrPrev)) &&...
                            all(texPtrPrev ~= 0)
                        Screen('DrawTextures', obj.prLayers('preview').ptr,...
                            texPtrPrev, [], rect_preview, angle, [], alpha);
                    end
                    
                    % draw schematic representations of stimuli to the
                    % preview window
                    obj.DrawStimSchematicsToPreview(buf, buf_stim);
                    
                else                 
                
                    % draw textures in a serial loop
                    numTextures = obj.prDrawBufferIdx - 1;
                    for t = 1:numTextures
                        
                        Screen('DrawTexture', obj.ptr, buf(t, 1), [],...
                            buf(t, 2:5), buf(t, 6), [], buf(t, 7));  
                        
                        if isSchematic
                            texPtr_preview =...
                                obj.prDrawBufferStim{t}.PreviewTexturePtr;
                            if ~isempty(texPtr_preview)
                                Screen('DrawTexture', obj.prLayers('preview').ptr,...
                                    texPtr_preview, [], buf(t, 2:5), buf(t, 6),...
                                    [], buf(t, 7));      
                                obj.DrawStimSchematicsToPreview(...
                                    buf(t, :), obj.prDrawBufferStim{t});
                            end
                        end
                        
                    end
                    
                end
            end
            
            % process PTB buffer - intended to send PTB commands at draw
            % time, currently not used and untested
            if obj.prPTBBufferIdx > 1
                warning('PTB Buffer is untested!')
                for i = 1:obj.prPTBBufferIdx - 1
                    Screen(obj.prPTBBuffer{i}{:});
                end
            end
            obj.prPTBBufferIdx = 1;            
            
            if obj.DrawTimingOnPreview && (nargin == 1 || showTiming)
                obj.DrawTiming
            end
            
            if obj.LightPatchEnabled
                obj.DrawLightPatch
            end
            
%             % draw calib stimlus, if one is active
%             if ~isempty(obj.ETCalibPoint) && obj.ETCalibPoint.Active
%                 obj.DrawCalibPoint
%             end
%             
%             % optionally draw light patch to main window
%             if obj.LightPatchStatus
%                 obj.DrawLightPatch
%             end
%             
%             % if ShowTestPattern is enabled, draw it now
%             if obj.ShowTestPattern
%                 obj.DrawTestPattern
%             end
            
        % layer compositing
        
            
            


%             % process sound buffer
%             if obj.prSoundBufferIdx > 1
%                 warning('Short sound playback is untested!')
%                 for s = 1:obj.prSoundBufferIdx
%                     stim = obj.prSoundBufferStim{s};
%                     PsychPortAudio('FillBuffer', obj.prSoundDevicePtr,...
%                         stim.SoundBufferPtr);
%                     PsychPortAudio('Start', obj.prSoundDevicePtr)
%                 end
%             end
            
            % copy draw pane to main window. All stimuli are now drawn to
            % the main window. The only drawing that happens now is copying
            % Task Engine layers to either the preview, or the main window.
            rect_dp_inner = Screen('Rect', obj.ptr);
            rect_dp_outer = Screen('Rect', obj.prWindowPtr);
            rect_dp = round(teCentreRect(rect_dp_inner, rect_dp_outer));
            Screen('DrawTexture', obj.prWindowPtr, obj.ptr, [], rect_dp) 
            
            % tell PTB that no more drawing will happen to the main window
            Screen('DrawingFinished', obj.prWindowPtr);     
            
%             else
%                 Screen('DrawTexture', obj.prWindowPtr, obj.prLayers('et_calib').ptr);
%             end
            
%             % optionally draw preview to main window
%             if obj.DrawPreviewOnMainWindow 
%                 Screen('DrawTexture', obj.prWindowPtr, obj.prLayers('preview').ptr);
%             end
%             
%             % optionally draw et face to main window
%             if obj.DrawETFaceOnMainWindow
%                 Screen('DrawTexture', obj.prWindowPtr, obj.prLayers('et_face').ptr);
%             end            
%             
%             % optionally draw calib to main window, and/or preview. Both
%             % are optional
%             if obj.DrawCalibOnMainWindow
%                 % draw to main window
%                 Screen('DrawTexture', obj.prWindowPtr, obj.prLayers('et_calib').ptr);
%             end               
% 
%             % optionally draw gaze on main window
%             if obj.DrawGazeOnMainWindow
%                 Screen('DrawTexture', obj.prWindowPtr, obj.prLayers('et_gaze').ptr);
%             end           
%             
  
%             
%             % clear overlays
%             obj.ClearLayer('et_face', 'et_gaze', 'timing');
% %             obj.ClearTexture(obj.prETFaceTexture);
% %             obj.ClearTexture(obj.prETGazeTexture);          
% %             obj.ClearTexture(obj.prTimingTexture);  
%             
%             % copy preview texture from previous frame to preview window
%             Screen('DrawTexture', obj.prPreviewPtr, obj.prLayers('preview').ptr);         
%             
%             if obj.prDisableStimulusDrawing
%                 % copy calibration point texture to the main and preview 
%                 % windows
%                 Screen('DrawTexture', obj.prPreviewPtr, obj.prLayers('et_calib_point').ptr);
%             end            
%             
% %             rect_inner = [0, 0, obj.Resolution]; 
% %             rect_outer = Screen('Rect', obj.prPreviewPtr);
% %             rect_preview = teCentreRect(rect_inner, rect_outer);
% %             Screen('DrawTexture', obj.prPreviewPtr, obj.prPreviewTexture,...
% %                 [], rect_preview);
% % % 
% %             if ~obj.prDisableStimulusDrawing
% %                 
% %             end
%             
%             % set preview texture to have same background colour as main
%             % window
%             Screen('FillRect', obj.prLayers('preview').ptr, obj.BackColour);
            
        end

        function DrawAOIs(obj)
            % extract AOI data and draw it to the ETGazeTexture. First pull
            % the AOI coords from the teEyeTracker instance, reshape,
            % select colours and draw to the texture. AOIs are drawn as an
            % outline, which is gradually filled in from the bottom to
            % represent the proportion looking time to that AOI. Finally
            % each AOI is labelled with its name and the proportion
            % looking time. This final text pass is slow, so may need to be
            % removed in case of timing difficulties. 
            
            if ~obj.hasAOIOverlay()
                return
            end
            
            obj.ClearLayer('et_aois');
            
            % get AOI data
            aoi_tab         = obj.EyeTracker.AOITable;
            numAOIs         = size(aoi_tab, 1);
            aoi_name        = obj.EyeTracker.AOIs.Keys;
            aoi_rect        = aoi_tab(:, 2:5);
            aoi_prop        = aoi_tab(:, 6);
            aoi_rect_px     = obj.ScaleRect(aoi_rect, 'rel2px');
            
            % any AOIs with prop == NaN must be replaces with zeros
            idx_nan = isnan(aoi_prop);
            aoi_prop(idx_nan) = ones(sum(idx_nan), 1);
            
            % fill rect to visualise proportion looking time
            aoi_h           = (aoi_rect_px(:, 4) - aoi_rect_px(:, 2)) .*...
                            (1 - aoi_prop);
            aoi_mult        = [...
                            aoi_rect_px(:, 1),...
                            aoi_rect_px(:, 2) + aoi_h,...
                            aoi_rect_px(:, 3),...
                            aoi_rect_px(:, 4)];
                        
            % get colours
            col_lt          = obj.COL_AOI_LIGHT;
            col_dk          = obj.COL_AOI_DARK;
            
            % reshape for PTB
            aoi_frame       = aoi_rect_px';
            aoi_fill        = aoi_mult';
            
            % draw AOIs
            Screen('FrameRect', obj.prLayers('et_aois').ptr,... % outine
                [col_dk, 225], aoi_frame, 5)
            Screen('FillRect', obj.prLayers('et_aois').ptr,...  % fill
                [col_lt, 100], aoi_fill)
            
            % label AOIs. Skip this if an async flip is in operation, as
            % Screen('DrawText') can throw errors otherwise
%             if Screen('AsyncFlipCheckEnd', obj.prWindowPtr) ~= 0                
                for a = 1:numAOIs
                    % prepare AOI name and proportion of gaze
                    aoi_str = sprintf('%s [%.2f]', aoi_name{a}, aoi_prop(a));
                    % draw text
                    if ~obj.DisableTextDrawing
                        Screen('DrawText', obj.prLayers('et_aois').ptr, aoi_str,...
                            aoi_rect_px(a, 1) + 8, aoi_rect_px(a, 2) + 8, col_dk);
                    end
                end
%             end
                    end
        
        function DrawGaze(obj)
            
            % clear previous frame from layers
            obj.ClearLayer('et_gaze')
            obj.ClearLayer('et_face')
            
            % get monitor and drawing pane resolution, calculate offset of
            % drawing pane to monitor edge (window limits)
            res_drawing = obj.Resolution;
            res_monitor = Screen('Rect', obj.prWindowPtr);
            offset_drawing = round((res_monitor(3:4) - res_drawing) / 2);
            
            % draw gaze
            
                % get the latest n samples of gaze
                t2 = teGetSecs;
                t1 = t2 - obj.prEyeTrackerPreviewGazeHistory;
                gaze = obj.EyeTracker.GetGaze(t1, t2);
                if isempty(gaze)
                    if obj.FullDebugOutput
                        teEcho('[tePresenter.DrawGaze]: No gaze data returned on this refresh.')
                    end
                    return
                end
                numSamps = size(gaze, 1);
                
                % A single fresh sample should be fully opaque.
                a_range = linspace(0, 255, numSamps)';
                val_l = isfinite(gaze(:, 4)) & gaze(:, 4) > 0 & all(isfinite(gaze(:, 2:3)), 2);
                val_r = isfinite(gaze(:, 19)) & gaze(:, 19) > 0 & all(isfinite(gaze(:, 17:18)), 2);
                val = val_l | val_r;

                % now preprocess the gaze, transform it to PTB coords, and
                % draw to the layer
                if any(val)
                    
                    % extract left/right x/y coords
                    gx_l = gaze(:, 2);
                    gy_l = gaze(:, 3);
                    gx_r = gaze(:, 17);
                    gy_r = gaze(:, 18);
                    % Ignore invalid eyes in the binocular average. These are
                    % drawing coordinates only. Keep the tracker samples intact.
                    gx_l(~val_l) = NaN;
                    gy_l(~val_l) = NaN;
                    gx_r(~val_r) = NaN;
                    gy_r(~val_r) = NaN;
                    
                    % determine if gaze is offscreen
                    gazeOffscreen_l = all(~val_l | gx_l < 0 | gx_l > 1 |...
                        gy_l < 0 | gy_l > 1);
                    gazeOffscreen_r = all(~val_r | gx_r < 0 | gx_r > 1 |...
                        gy_r < 0 | gy_r > 1);
                    gazeOffscreen = gazeOffscreen_l && gazeOffscreen_r;
                    
                    % scale gaze to pixels
                    gx_l = round(gx_l * res_drawing(1)) + offset_drawing(1);
                    gy_l = round(gy_l * res_drawing(2)) + offset_drawing(2);
                    gx_r = round(gx_r * res_drawing(1)) + offset_drawing(1);
                    gy_r = round(gy_r * res_drawing(2)) + offset_drawing(2);   
                    
                    % average by taking available eyes, or mean of
                    % both if both visible
                    gx_a = nan(numSamps, 1);
                    gy_a = nan(numSamps, 1);
                    gx_a(val) =...
                        round(nanmean([gx_l(val), gx_r(val)], 2));
                    gy_a(val) =...
                        round(nanmean([gy_l(val), gy_r(val)], 2));
                    
                    % dot radius
                    radius = obj.prEyeTrackerPreviewGazeRadius;
                    
                    % make non valid samples invisible by setting
                    % their alpha value to 0 (their position is
                    % NaN)
                    a_range(~val_l & ~val_r) = 0;
                    
                    % reshape dots into row vector for PTB
                    dots = [gx_l', gx_r', gx_a'; gy_l', gy_r', gy_a'];
                    
                    % colour dots according to eye, setting alpha
                    % to fade out over time
                    col = [...
                        repmat(obj.COL_ET_LEFT, numSamps, 1), a_range;...
                        repmat(obj.COL_ET_RIGHT, numSamps, 1), a_range;...
                        repmat(obj.COL_ET_AVG, numSamps, 1), a_range];    
                    
                    % draw
                    validDots = all(isfinite(dots), 1);
                    Screen('DrawDots', obj.prLayers('et_gaze').ptr, dots(:, validDots), ...
                        radius, col(validDots, :)', [], 1);
                end
            
        % if both eyes are missing, or if both eyes are off-screen,
        % then optionally display a message about this. 
        
            % gazeOffscreen was calculated earlier, assuming there was some
            % gaze data. Update it now with a logical OR, so that we
            % present the message if there is no gaze data, or if the gaze
            % is offscreen
            gazeOffscreen = ~any(val) || gazeOffscreen;
            if gazeOffscreen && obj.DrawGazeOffscreenMessage
                
                msg = 'NOT LOOKING';
                
                % find centre of texture
                cx = obj.Resolution(1) / 2;
                cy = obj.Resolution(2) / 2;
                
                % set font size
                oldFontSize = Screen('TextSize', obj.prLayers('et_gaze').ptr, 64);
                
                % get bounds of text box
                tb = Screen('TextBounds', obj.prLayers('et_gaze').ptr, msg, 0, 0);
                
                % centre text box in texture
                tb = teCentreRect(tb, res_monitor);
%                 tb = teCentreRect(tb, [0, 0, obj.Resolution]);
                
                % draw red background
                rect_redbg_inner = Screen('Rect', obj.ptr);
                rect_redbg_outer = Screen('Rect', obj.prWindowPtr);
                rect_redbg = teCentreRect(rect_redbg_inner, rect_redbg_outer);
                Screen('FillRect', obj.prLayers('et_gaze').ptr,...
                    [200, 000, 000, 180], rect_redbg);
                
                % draw text, shadow first, then overlay
                if ~obj.DisableTextDrawing
                    Screen('DrawText', obj.prLayers('et_gaze').ptr, msg, tb(1) + 1, tb(2) + 1,...
                        [000, 000, 000, 255], [000, 000, 000, 000]);
                    Screen('DrawText', obj.prLayers('et_gaze').ptr, msg, tb(1), tb(2),...
                        obj.COL_LABEL_FG, [000, 000, 000, 000]);
                end
                
                % draw frame, again with a shadow
                rect_frame = tb + [-20, -20, 20, 20];
                Screen('FrameRect', obj.prLayers('et_gaze').ptr,...
                    [000, 000, 000], rect_frame + 1, 3);
                Screen('FrameRect', obj.prLayers('et_gaze').ptr,...
                    obj.COL_LABEL_FG, rect_frame, 3);
                
                % restore font size
                Screen('TextSize', obj.prLayers('et_gaze').ptr, oldFontSize);
                
            end
            
            % draw et face
            % get x, y, z pos of each eye
            x1 = nanmean(gaze(:, 13));
            y1 = nanmean(gaze(:, 14));
            x2 = nanmean(gaze(:, 28));
            y2 = nanmean(gaze(:, 29));
            z1 = nanmean(gaze(:, 15));
            z2 = nanmean(gaze(:, 30));                        
            % average x, y, to get centre of eyes
            x = 1 - nanmean([x1, x2]);
            y = nanmean([y1, y2]);                        
            % average eyes on z axis, relative to centre of
            % track box 
            z  = 0.5 + nanmean([z1, z2]);
            % calculate angle vectors for head angle against 90
            % degree plane
            v1 = [x2 - x1, y2 - y1];
            v2 = [1, 0];
            % compute angle
            angle = 180 + atan2d(det([v1;v2]),dot(v1,v2));
            % process validity
            if ~val_l(end) && ~val_r(end)
                % no eyes
                angle = obj.prETFaceAngle;
                f_tex_win = obj.prTexture_ETFaceNone;
            elseif ~val_l(end) && val_r(end)
                % right eye
                angle = obj.prETFaceAngle;
                f_tex_win = obj.prTexture_ETFaceRight;
            elseif val_l(end) && ~val_r(end)
                % left eye
                angle = obj.prETFaceAngle;
                f_tex_win = obj.prTexture_ETFaceLeft;
            else
                f_tex_win = obj.prTexture_ETFaceBoth;
            end 
            if isfinite(angle), obj.prETFaceAngle = angle; end
            % make rect for main window. This will be half
            % the height of the screen, scaled by aspect ratio
            rect_main = Screen('Rect', obj.prLayers('et_face').ptr);
%             rect_main = [0, 0, obj.ScalePoint(obj.DrawingSize, 'cm2px')];
            w_main = rect_main(3);
            h_main = rect_main(4);
            % window: get centre of face, using eye pos
            x_px_win = x * w_main;
            y_px_win = y * h_main;                        
            % define size of face
            f_h_px_win = h_main / 2;                        
            f_w_px_win = (h_main / 2) * obj.prAR_ETFace;
            % make rect
            f_rect_win = round([...
                x_px_win - ((f_w_px_win / z) / 2),...
                y_px_win - ((f_h_px_win / z) / 2)+ (f_h_px_win / 9),...
                x_px_win + ((f_w_px_win / z) / 2),...
                y_px_win + ((f_h_px_win / z) / 2)+ (f_h_px_win / 9)]);
            % set alpha according to mean validity
            f_alpha_win = mean(val_l | val_r);
            % calculate position of outline representing ideal
            % position in centre of track box
            x_ol = 0.5; 
            y_ol = 0.5;
            z_ol = 1;
            % window: get centre of face, using eye pos
            x_px_win_ol = x_ol * w_main;
            y_px_win_ol = y_ol * h_main;                            
            % make rect
            f_rect_win_ol = round([...
                x_px_win_ol - ((f_w_px_win / z_ol) / 2),...
                y_px_win_ol - ((f_h_px_win / z_ol) / 2)+ (f_h_px_win / 9),...
                x_px_win_ol + ((f_w_px_win / z_ol) / 2),...
                y_px_win_ol + ((f_h_px_win / z_ol) / 2)+ (f_h_px_win / 9)]);                                                                   
            % draw et face
            % Missing head position must not invalidate the reference outline.
            if all(isfinite(f_rect_win)) && isfinite(angle) && z > 0 && ...
                    f_rect_win(3) > f_rect_win(1) && f_rect_win(4) > f_rect_win(2)
                Screen('DrawTexture', obj.prLayers('et_face').ptr, f_tex_win, ...
                    [], f_rect_win, angle, [], f_alpha_win);
            end
            % draw et face outline
            Screen('DrawTexture', obj.prLayers('et_face').ptr,...
                obj.prTexture_ETFaceOutline, [], f_rect_win_ol);
        end
        
        function DrawTaskDetails(obj)
            
            % clear texture
            obj.ClearLayer('task_details')
            
            % set font size
            prevTextSize = Screen('TextSize', obj.prLayers('task_details').ptr, 50);
            
            % build task/trial number strings
            if ~isempty(obj.prCurrentTask)
                str_task = sprintf('Task: %s', obj.prCurrentTask);
            else
                str_task = 'Task: none';
            end
            if ~isempty(obj.prCurrentTrial)
                str_trial = sprintf('Trial: %d', obj.prCurrentTrial);
            else
                str_trial = 'Trial: n/a';
            end
            
            % cat strings
            str = sprintf('%s | %s', str_task, str_trial);
            
            % get size of text
            bounds = Screen('TextBounds', obj.prLayers('task_details').ptr, str);
            tw = bounds(3);
            th = bounds(4);
            
            % calculate rect
            w = obj.prLayers('task_details').w;
            h = obj.prLayers('task_details').h;
            x = w - tw - 8;
            y = th + 2;
            
            % draw white with black shadow for readability
            if ~obj.DisableTextDrawing
                Screen('DrawText', obj.prLayers('task_details').ptr, str, x, y,...
                    [255, 255, 255, 255], [000, 000, 000, 50]);
            end
            
            % restore font size
            Screen('TextSize', obj.prLayers('task_details').ptr, prevTextSize);
            
        end
        
        function DrawCalibPoint(obj, pt)
            if nargin == 1
                pt = obj.ETCalibPoint;
            end
            if isempty(pt) || ~pt.Active
                return
            end
            
%             if obj.prDisableStimulusDrawing
                % clear texture
                obj.ClearLayer('et_calib_point')
                % convert normalised ET coords to pixels
                res = Screen('Rect', obj.prWindowPtr);
                px = pt.X * res(3);
                py = pt.Y * res(4);
                dia = pt.Diameter * res(3);
                rect = teRectFromDims(px, py, dia, dia);
                Screen('DrawTexture', obj.prLayers('et_calib_point').ptr,...
                    pt.Stim.TexturePtr, [], rect, pt.Rotation);
%             else
%                 % convert [x, y] coords and radius from noramlised coords to
%                 % cm
%                 centre = obj.ScalePoint([pt.X, pt.Y],...
%                     'rel2cm');
%                 dia = obj.ScaleValue(pt.Diameter, 'rel2cmx');
%                 rect = teRectFromDims(centre(1), centre(2), dia, dia);
%                 % draw
%                 obj.DrawStim(pt.Stim, rect, pt.Rotation);
%             end
%             pt.Update
        end        
        
        function DrawTiming(obj)
            col_fg = obj.COL_LABEL_FG;
            % timing - draw frame and label first
            if obj.DrawTimingOnPreview && obj.prTimingIdx ~= 1
                obj.ClearLayer('timing')
                % get width and height
                w_timing = obj.CONST_TIMING_PREVIEW_W;
                h_timing = obj.CONST_TIMING_PREVIEW_H;
                yax_w_tg = 0;
                % rect for graph
                rect_tg = [0, 0, w_timing - yax_w_tg, h_timing];
                Screen('FrameRect', obj.prLayers('timing').ptr, [0, 0, 0],...
                    rect_tg + 3, 3)
                Screen('FrameRect', obj.prLayers('timing').ptr, col_fg,...
                    rect_tg, 3)

                % draw timing graph
                numFramesBack = 120;                 
                % get number of frames
                f2 = obj.prTimingIdx - 1;
                f1 = obj.prTimingIdx - numFramesBack;
                % correct if out of bounds
                if f2 < 1, f2 = 1; end              
                if f1 < 1, f1 = 1; end
                numFramesNeeded = f2 - f1 + 1;
                % define ft range
                fps_range = [120, 60, 30, 15];
                ft_range = 1000 ./ fps_range;
                % get data
                ft = obj.prTimingBuffer(f1:f2, 12)';
                x = (0:numFramesNeeded - 1) / numFramesNeeded;
                valid = isfinite(ft);
                ft = ft(valid);
                x = x(valid);
                numFramesNeeded = numel(ft);
                if isempty(ft), return, end
                % scale data to graph
                gw = w_timing - yax_w_tg;
                gh = h_timing;
                x = round(x * gw);
                prop = (ft / max(ft_range));
                y = round(prop * gh);
                % colour dots by proportion of target frame time out
                tar_ft = obj.TargetFrameTime * 1000;
                delta = ft - tar_ft;
                delta(delta < 0) = 0;
                colProp = 1 - (delta / tar_ft);
                colProp = max(0, min(1, colProp));
                cols = [repmat(200, 1, numFramesNeeded); colProp * 200; colProp * 200];             
                % draw target line
                targY = gh * (tar_ft / max(ft_range));
                Screen('DrawLine', obj.prLayers('timing').ptr, [0, 255, 0], 0, targY,...
                    gw, targY, 3);
                str = sprintf('%.1fms', tar_ft);
                if ~obj.DisableTextDrawing
                    Screen('DrawText', obj.prLayers('timing').ptr, str,...
                        gw, targY, col_fg);
                end
                % draw
                Screen('DrawDots', obj.prLayers('timing').ptr, [x; y], 5, cols);   
%                 % draw texture to preview
%                 rect_timingTex = [res_monitor(1) - w_timing, res_monitor(2) - h_timing,...
%                     res_monitor(1), res_monitor(2)];
%                 Screen('DrawTexture', obj.prLayers('preview').ptr,...
%                     obj.prLayers('timing').ptr, [], rect_timingTex)
            end
        end
        
        function DrawLightPatch(obj)
        % first check that the light patch is enabled. If not, then throw a
        % warning and exit. Otherwise, check whether the light patch is on.
        % If not, exit, otherwise draw it. 
        % To draw it we first find the corner of the screen and work out a
        % rect based on the LightPatchSize property. Then use FillRect to
        % draw a white patch at that location. Note that this function
        % draws to the offscreen window containing the stimuli, so the
        % light patch will appear (albeit one frame behind) on the preview
        % window, too. This is by design, so that an experimenter can check
        % that the patch is being drawn. 
        
            % check enabled and status
            if ~obj.LightPatchEnabled
                return
            end
            
            % determine colour of light patch (white or black) depending
            % upon status
            if obj.LightPatchStatus
                col = [255, 255, 255];
            else
                col = [000, 000, 000];
            end
            
        % calculate rect for drawing

            innerRect = [0, 0, obj.LightPatchSize];
            outerRect = Screen('Rect', obj.MonitorNumber);
            rect = teRectFromPreset(innerRect, outerRect,...
                obj.LightPatchPositionPreset);
            
        % draw
        
            Screen('FillRect', obj.prLayers('light_patch').ptr, col, rect)
            
        end
                    
        function DrawBackColour(obj)
            % check window open
            if ~obj.prWindowOpen
                error('Window must be open.')
            end
            % draw
            Screen('FillRect', obj.ptr, obj.prBackColour);
%             Screen('FillRect', obj.prWindowPtr, obj.prBackColour);
        end     
        
        function DrawStimSchematicsToPreview(obj, buf, buf_stim)
        % draw schematic representation of a stimulus to the preview. This
        % means drawing an orange square and labelling it with the stim
        % name/filename. 
        
            if isempty(buf) || isempty(buf_stim), return, end
            if size(buf, 1) ~= length(buf_stim)
                error('Size mismatch between draw buffer and buffered stimulus objects.')
            end
            
            numStim = size(buf, 1);
            
            fontSize = round(16 / obj.prPreviewScale);
            oldFontSize = Screen('TextSize', obj.prLayers('previewschema').ptr, fontSize);
            
            % draw buffer cols
            % 1 = main window PTR
            % 2-5 = rect
            % 6 = rot?
            % 7 = alpha
            % 8 = preview ptr
            
          % reshape
            texPtr      = buf(:, 1)';
            texPtrPrev  = buf(:, 8');
            rect        = buf(:, 2:5)';
            angle       = buf(:, 6)';
            alpha       = buf(:, 7)';
            
            % draw frames
            Screen('FrameRect', obj.prLayers('previewschema').ptr, obj.COL_TE_DARKPURPLE,...
                rect, 2);
            Screen('FillRect', obj.prLayers('previewschema').ptr, [obj.COL_TE_PURPLE, 50],...
                rect, 2);
            
            % draw labels
            for s = 1:numStim
                
                % stimulus object label
                if ~isempty(buf_stim{s}.Name)
                    str_lab = buf_stim{s}.Name;
                elseif ~isempty(buf_stim{s}.Filename)
                    str_lab = buf_stim{s}.Filename;
                else
                    str_lab = 'Unamed Stimulus';
                end
                
                % stimulus status
                str_status = buf_stim{s}.State;
                
                % (if movie) current time
                if buf_stim{s}.isMovie &&...
                        ~isnan(buf_stim{s}.CurrentTime) &&...
                        ~isnan(buf_stim{s}.Duration)
                    str_mov = sprintf('%.1fs / %.1fs',...
                        buf_stim{s}.CurrentTime, buf_stim{s}.Duration);
                else
                    str_mov = '';
                end
                
                % convert rect to pixels
                x = rect(1, s)';
                y = rect(2, s)' + 8;
                
                if ~obj.DisableTextDrawing
                    [~, ~, th] = Screen('DrawText', obj.prLayers('previewschema').ptr, str_lab,...
                        x, y, obj.COL_LABEL_FG);    
                    y = y + th;
                    [~, ~, th] = Screen('DrawText', obj.prLayers('previewschema').ptr, str_status,...
                        x, y, obj.COL_LABEL_FG);    
                    y = y + th;
                    [~, ~, ~] = Screen('DrawText', obj.prLayers('previewschema').ptr, str_mov,...
                        x, y, obj.COL_LABEL_FG);
                end
            end
            
            Screen('TextSize', obj.prLayers('previewschema').ptr, oldFontSize);            
        
        end
        
        function CompositeMainWindow(obj)
            obj.doComposite(obj.prWindowPtr, 'drawOnWindow', 'main');
        end
        
        function CompositePreviewWindow(obj)
            obj.doComposite(obj.prPreviewPtr, 'drawOnPreview', 'preview');
        end
        
        function UpdateStimuli(obj)
        % perform any updates for currently playing stimuli
        
            if isempty(obj.Stim), return, end
        
            % update frames for playing movies. First we get a logical
            % vector representing which movie stimuli are currently
            % playing. We then loop through and update all relevant
            % stimuli.
            needsFrame = find(cell2mat(obj.Stim.Playing) &...
                cell2mat(obj.Stim.isMovie));
            for s = 1:length(needsFrame)
                obj.UpdateMovieStimulus(obj.Stim.Items(needsFrame(s)));
            end
            
            % update time index for sounds
            needsTimeIndex = find(cell2mat(obj.Stim.Playing) &...
                cell2mat(obj.Stim.isSound));
            for s = 1:length(needsTimeIndex)
                obj.UpdateSoundStimulus(obj.Stim.Items(needsTimeIndex(s)));
            end
            
        end
        
        function UpdateMovieStimulus(obj, stim)
            % provides updates to any movie stimulus. We call PTB to get a
            % new frame from gstreamer. If that frame was valid, we delete
            % texture holding the previous frame, and update the teStim
            % instance with: 1) the texture pointer of the current frame;
            % 2) the current movie time; and 3) the LastTouched property. 
            %
            % If the returned texture pointer is -1, this indicates EOF and
            % the teStim is stopped.
            if ~isa(stim, 'teStim')
                error('''stim'' must be a teStim instance.')
            end
            
            % get frame
            [texPtr, movTime] =...
                Screen('GetMovieImage', obj.prWindowPtr,...
                stim.MoviePtr, 0);  
            if movTime >=0
                stim.CurrentTime = movTime;
            end
            
            if obj.prDoSchematic
                [texPtrPrev, movTimePrev] = Screen('GetMovieImage', obj.prPreviewPtr,...
                stim.MoviePtr, 0);
            else
                texPtrPrev = nan;
                movTimePrev = nan;
            end
            
            if obj.FullDebugOutput
                teEcho('Update stim %s, main ptr=%d, preview ptr=%d, movTime=%.2f, movTimePrev=%.2f\n',...
                    stim.Name, texPtr, texPtrPrev, movTime, movTimePrev);
            end
            
            % check that a frame was returned
            if texPtr == 0 && movTime ~= -1
            % no frame returned, because we're checking faster than the
            % video's framerate
                stim.gotNewFrame = false;
                
            elseif texPtr > 0
            % new frame returned
            
                % delete last texture (if present)
                if ~isnan(stim.TexturePtr) && stim.TexturePtr > 0
                    Screen('Close', stim.TexturePtr);
                end                       

                % save new texture ptr to stim object
                stim.TexturePtr = texPtr;
                % tell stim that it got a new frame
                stim.gotNewFrame = true;
                % update last touched time
                stim.LastTouched = teGetSecs;
                
            elseif texPtr == -1 || texPtrPrev == -1 ||...
                    stim.Duration - stim.CurrentTime < (1 / obj.FPS) 
            % EOF
            
                if obj.FullDebugOutput 
                    teEcho('End of video file...');
                end
                
                % movie finished
                obj.StopStim(stim)
                stim.gotNewFrame = false;
                
                if obj.FullDebugOutput 
                    teEcho('Stopped video file\n');
                end                
                
            end
            
            % if a new preview texture has been returned, close the
            % previous frame's texture and assign this frame's texture to
            % the stim object. Even though in schematic mode we won't get
            % all frames of the movie, this will give a low frame rate
            % rendition in the preview window
            if obj.prDoSchematic && texPtrPrev > 0
                if ~isempty(stim.PreviewTexturePtr) &&...
                        ~isnan(stim.PreviewTexturePtr) &&...
                        stim.PreviewTexturePtr > 0
                    Screen('Close', stim.PreviewTexturePtr);
                end
                stim.PreviewTexturePtr = texPtrPrev;
            end
                
                
                
        end
        
        function UpdateSoundStimulus(~, stim)
        % updates currently playing sound stimulus. Gets the current time
        % position from PTB and sets the teStim's prCurrentTime property
        
            % check stim type
            if ~isa(stim, 'teStim')
                error('''stim'' must be a teStim instance.')
            end
            if ~stim.isSound
                error('''stim'' must have a type of ''sound''.')
            end
            
            % get time from ptb
            stim.CurrentTime = Screen('GetMovieTimeIndex', stim.SoundPtr);
            
        end
        
        function UpdateEyeTracker(obj)
            % here we perform all update tasks related to the eye tracker.
            % The first of these is to get the most recent gaze data from
            % the teEyeTracker class by calling it's Update method. We then
            % use the data in the teEyeTracker to draw gaze, AOIs, and the
            % et face textures. 
            
            % if eye tracker is not in a valid state, return. This mostly
            % happens in non-ET paradigms
            if ~obj.EyeTracker.Valid, return, end
            
            % get gaze data, update AOIs
            obj.EyeTracker.Update

            % now use the latest gaze to draw eye tracking information to
            % a texture (a task enging layer). 
            % AOIs
            obj.DrawAOIs
            % gaze and ET face
            obj.DrawGaze 
        end
        
        function UpdatePreview(obj)  

            if obj.prDoComposite
                % copy draw pane to preview
                obj.ClearLayer('preview');
                Screen('DrawTexture', obj.prLayers('preview').ptr, obj.ptr); 
            else
                % todo
            end
            
%             % optionally draw calibration to preview
%             if obj.DrawCalibOnPreview  
%                 Screen('DrawTexture', obj.prLayers('preview').ptr,...
%                     obj.prLayers('et_calib').ptr);
%             end
%             
%             % draw gaze on preview
%             Screen('DrawTexture', obj.prLayers('preview').ptr, obj.prLayers('et_gaze').ptr)       
            
            % draw face to preview
            res_drawing = obj.Resolution;
            res_monitor = Screen('Rect', obj.MonitorNumber);
            res_monitor = res_monitor(3:4);
            rect_etface = Screen('Rect', obj.prLayers('et_face').ptr) .* .5;
            rect_etface = teRectFromPreset(rect_etface,...
                [0, 0, res_monitor], 'bottomleft');            
            Screen('DrawTexture', obj.prLayers('preview').ptr,...
                obj.prLayers('et_face').ptr, [], rect_etface);  
            
            % draw task details
            Screen('DrawTexture', obj.prLayers('preview').ptr,...
                obj.prLayers('task_details').ptr)
            
            % draw schematic
            Screen('DrawTexture', obj.prLayers('preview').ptr,...
                obj.prLayers('previewschema').ptr)
            
            % clear schematic
            obj.ClearLayer('previewschema');
            
        end
        
        function BufferPTB(obj, varargin)
            obj.prPTBBuffer(obj.prPTBBufferIdx) = {varargin};
            obj.prPTBBufferIdx = obj.prPTBBufferIdx + 1;
        end
        
        function ClearTexture(obj, texPtr, bgCol)
            % if not specified, bg colour is black/invisible, but if a
            % value is passed that will be used
            if ~exist('bgCol', 'var') || isempty(bgCol)
                bgCol = [0, 0, 0, 0];
            end
            
            Screen('BlendFunction', texPtr, GL_ONE, GL_ZERO);
            Screen('FillRect', texPtr, bgCol)
            Screen('BlendFunction', texPtr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
                obj.CONST_ALPHA_BLEND_FACTOR_DEST);
        end
        
        function ClearDrawBuffer(obj)
            obj.prDrawBuffer = nan(obj.CONST_DEF_DRAW_BUFFER_SIZE, 8);
                    obj.prDrawBufferStim = cell(obj.CONST_DEF_DRAW_BUFFER_SIZE, 1);
            obj.prDrawBufferIdx = 1;   
        end
        
        function Pause(obj)
        % loop until pause is cancelled, drawing the ET face. If
        % recalibration is requested during a pause, then the presenter is
        % first unpaused, and then calibration happens - so as not to
        % return the user to a paused state after calibration.
            
            % echo, set paused flag, set et face draw flag
            teTitle('PAUSED: Press p to continue...'); teLine;
            obj.Paused = true;
            obj.DrawETFaceOnMainWindow = true;
            
            % loop until unpaused, or an exit or recalib request is made
            while obj.PauseRequested && ~obj.ExitTrialNow &&...
                    ~obj.CalibRequested
                obj.RefreshDisplay;
            end
            
            % turn off et face, unset paused flag
            obj.DrawETFaceOnMainWindow = false;
            obj.Paused = false;
            
            % handle recalib request after pausing
            if obj.CalibRequested
                obj.ETGetEyesAndCalibrate;
                obj.PauseRequested = false;
            end
            
        end
        
        function StampForVideo(obj)
        % stamps a video with time and session information. This is done in
        % three ways: 
        % 
        % 1) each corner of the screen is coloured red, green,
        % blue and white - these markers are used offline to detect the
        % sync point; 
        %
        % 2) draw a QR code to the screen with session
        % information, this is used to identify a video by automatic
        % offline processing; 
        %
        % 3) write session information as text to the screen, this is used
        % for manual idenfitication
        %
        % This is drawn for five seconds, so that offline processing only
        % needs to check every five seconds, then work back to the onset of
        % the corner markers. The timestamp in the QR code and the text
        % will refer to the onset of these markers. 
        
            teEcho('\nStamping video with GUID [%s]...', obj.Tracker.GUID);
        
        % get screen dimensions
            
            w = obj.prLayers('screenflash').w;
            h = obj.prLayers('screenflash').h;
        
        % define corner marker rects and colours
            
            % corner marker width/height
            w_mrk = 70;
            % rects
            rect_mrk(1:4, 1:4) = [...
                0,          0,          w_mrk,      w_mrk       ;...    % top left
                w - w_mrk,  0,          w,          w_mrk       ;...    % top right
                0,          h - w_mrk,  w_mrk,      h           ;...    % bottom left
                w - w_mrk,  h - w_mrk,  w,          h           ];      % bottom right
            % colours
            col_mrk(1:4, 1:3) = [...
                255, 000, 000   ;...
                000, 255, 000   ;...
                000, 000, 255   ;...
                255, 255, 255];
            
        % fade screen from black to white
        
            obj.ClearLayer('screenflash')
            obj.prLayers('screenflash').drawOnWindow = true;
            obj.prLayers('screenflash').drawOnPreview = true;
            
            % define keyframes for luminance
            kf = teKeyFrame2;
            kf.Data = [ 0,  000 ;...
                        1,  255 ];
            kf.Duration = 1;
            kf.TimeFormat = 'normalised';
            
            % loop
            onset = teGetSecs;
            while teGetSecs - onset < kf.Duration
                lum = kf.GetValue(teGetSecs - onset);
                Screen('FillRect', obj.prLayers('screenflash').ptr, [lum, lum, lum]);
                obj.RefreshDisplay;
            end
            
        % calculate future timestamp of when the QR code will be presented.
        % This will be used to schedule the key screen flip. Set it for
        % one second from now (to allow time to make the QR code etc.)
        
            onsetTime = teGetSecs + 1;
            gsOnsetTime = GetSecs + 1;
            
        % prepare details - interrogate the teTracker's private prVariables
        % property. This lists all variables that have been defined in the
        % tracker (this can vary session-to-session). Form here, build a
        % struct with the variable values in them. 
        
            % get tracker vars
            trackerVars = obj.Tracker.prVariables;
            % extract var names
            varNames = trackerVars(:, 1);
            % extract values
            varVals = cellfun(@(x) obj.Tracker.(x), varNames, 'uniform',...
                false);
            % add GUID
            varNames{end + 1} = 'GUID';
            varVals{end + 1} = obj.Tracker.GUID;
            % add datestamp
            varNames{end + 1} = 'Date_Time';
            varVals{end + 1} = datetimeStr;
            % add timestamp
            varNames{end + 1} = 'Task_Engine_Timestamp';
            varVals{end + 1} = sprintf('%.4f', onsetTime);
            
        % make QR code. Do this by serialising the session details struct
        % (which makes uint8) and converting to char. 
        
            % cell array to hold GUID and timestamp
            c{1} = obj.Tracker.GUID;
            c{2} = onsetTime;
            % make char
            msg = sprintf('%s#%.8f', c{:});
            % make QR
            qr = encode_qr(msg, [300, 300]) .* 255;
            % make texture
            tex_qr = Screen('MakeTexture', obj.prWindowPtr, qr);
            releaseQR = onCleanup(@() Screen('Close', tex_qr));
            % compute dimensions
            cx = w / 2;
            cy = h / 2;
            % find width or height, whichever is shorter
            screenExt = min([w, h]);
            qr_w = round(screenExt * .5);
            rect_qr = [...
                cx - (qr_w / 2),...
                rect_mrk(1, 4),...
                cx + (qr_w / 2),...
                rect_mrk(1, 4) + qr_w];
            
        % format session summary for display. 
        
            % summarise in cell array
            smryCell = cellfun(@(vars, vals)...
                sprintf('%s: %s\n', vars, vals),...
                varNames, varVals, 'uniform', false);
            % convert to string
            smryStr = horzcat(smryCell{:});
            % get text bounds
            textLines = cellfun(@(vars, vals) sprintf('%s%s', vars, vals),...
                varNames, varVals, 'uniform', false);
            bounds = cellfun(@(x) Screen('TextBounds', obj.prWindowPtr, x),...
                textLines, 'uniform', false);
            bounds = vertcat(bounds{:});
            tw = max(bounds(:, 3) - bounds(:, 1));
            % find space to write summary under qr code
            y1 = rect_qr(4);
            y2 = rect_mrk(4, 2);
            rect_str = [...
                cx - (tw / 2),...
                y1,...
                cx + (tw / 2),...
                y2];
            
        % draw
        
            % black background
            Screen('FillRect', obj.prLayers('screenflash').ptr, [000, 000, 000]);
            % corner markers
            Screen('FillRect', obj.prLayers('screenflash').ptr, col_mrk', rect_mrk');
            % qr
            Screen('DrawTexture', obj.prLayers('screenflash').ptr, tex_qr, [], rect_qr, [], 0);
            % text
            old_fontSize = Screen('TextSize', obj.prLayers('screenflash').ptr, 26);
            old_fontName = Screen('TextFont', obj.prLayers('screenflash').ptr, 'menlo');
            DrawFormattedText(obj.prLayers('screenflash').ptr, smryStr, rect_str(1), 'center',...
                [255, 255, 255], [], [], [], [], [], rect_str);
            Screen('TextSize', obj.prLayers('screenflash').ptr, old_fontSize);
            Screen('TextFont', obj.prLayers('screenflash').ptr, old_fontName);
            % refresh
            flipTime = obj.RefreshDisplay;
            % send marker
            obj.SendRegisteredEvent('SYNC', flipTime);
            
        % hold for 5s
            
            WaitSecs(5);
            teEcho('done.\n');
            
            obj.prLayers('screenflash').drawOnWindow = false;
            obj.prLayers('screenflash').drawOnPreview = false;
            
            % blank screen
            obj.RefreshDisplay;
            
        end
            
        % scaling
        function scaled = ScaleValue(obj, vals, operation)
            % scale a single value 
            if ~isnumeric(vals) || ~isvector(vals)
                error('Coords value must be numeric and scalar or vector.')
            end
            % for operations that require knowledge of monitor size, throw
            % an error if that info has not been set
            if ~obj.prScalingValid && instr(operation, 'cm') &&...
                    ~instr(operation, 'inches')
                error('Cannot scale using cm without setting MonitorSize.')
            end
            numVals = length(vals);
            scaled = zeros(size(vals));
            for v = 1:numVals
                switch operation
                    case 'inches2cm'
                        scaled(v) = vals(v) * 2.54;
                    case 'cm2inches'
                        scaled(v) = vals(v) / 2.54;
                    case 'cm2pxx'
                        scaled(v) = round(vals(v) * obj.prPxPerCm(1));
                    case 'cm2pxy'
                        scaled(v) = round(vals(v) * obj.prPxPerCm(2));  
                    case 'cm2relx'
                        scaled(v) = vals(v) / obj.DrawingSize(1);
                    case 'cm2rely'
                        scaled(v) = vals(v) / obj.DrawingSize(2);                    
                    case 'rel2cmx'
                        scaled(v) = vals(v) * obj.DrawingSize(1);
                    case 'rel2cmy'
                        scaled(v) = vals(v) * obj.DrawingSize(2);                    
                    case 'px2relx'
                        scaled(v) = vals(v) / obj.Resolution(1);
                    case 'px2rely'
                        scaled(v) = vals(v) / obj.Resolution(2);                    
                    case 'rel2pxx'
                        scaled(v) = round(vals(v) * obj.Resolution(1));
                    case 'rel2pxy'
                        scaled(v) = round(vals(v) * obj.Resolution(2));
                    case 'px2cmx'
                        scaled(v) = vals(v) * obj.prCmPerPx(1);
                    case 'px2cmy'
                        scaled(v) = vals(v) * obj.prCmPerPx(2);  
                    otherwise 
                        msg{1} = 'Unknown operation. Supported operations are:';
                        msg{2} = 'inches2cm, cm2inches, cm2pxx, cm2pxy, cm2relx, cm2rely';
                        msg{3} = 'rel2cmx, rel2cmy, px2relx, px2rely, rel2pxx, rel2pxy, px2cmx, px2cmy';
                        error('%s\n', msg{:})
                end
            end
        end
        
        function scaled = ScalePoint(obj, point, operation)
            % scale a point (x, y coord)
            if ~isnumeric(point) || size(point, 2) ~= 2
                error('point value must be a numeric vector with two elements.')
            end
            % multiple rects can be supplied as rows
            num = size(point, 1);
            scaled = zeros(size(point));
            for p = 1:num
                switch lower(operation)
                    case 'inches2cm'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'inches2cm');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'inches2cm');
                    case 'cm2inches'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'cm2inches');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'cm2inches');
                    case 'cm2px'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'cm2pxx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'cm2pxy');                    
                    case 'cm2rel'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'cm2relx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'cm2rely');                    
                    case 'rel2cm'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'rel2cmx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'rel2cmy');                    
                    case 'px2rel'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'px2relx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'px2rely');                    
                    case 'rel2px'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'rel2pxx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'rel2pxy');                    
                    case 'px2cm'
                        scaled(p, 1) = obj.ScaleValue(point(p, 1), 'px2cmx');
                        scaled(p, 2) = obj.ScaleValue(point(p, 2), 'px2cmy');                    
                    otherwise 
                        msg{1} = 'Unknown operation. Supported operations are:';
                        msg{2} = 'inches2cm, cm2inches, cm2px, cm2rel, rel2cm, px2rel, rel2px, px2cm';
                        error('%s\n', msg{:})
                end 
            end
        end
        
        function scaled = ScaleRect(obj, rect, operation)            
            % scale a rect (x1, y1, x2, y2)
            
            % check for rect vector that has been transposed (col
            % vector)
            if isvector(rect) && size(rect, 1) == 4
                rect = rect';
            end            
            % check arg
            if ~isnumeric(rect) ||size(rect, 2) ~= 4
                error('rect value must be a numeric matrix of size [n, 4].')
            end
            % multiple rects can be supplied as rows
            num = size(rect, 1);
            scaled = zeros(size(rect));
            for r = 1:num
                switch lower(operation)
                    case 'inches2cm'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'inches2cm');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'inches2cm');
                    case 'cm2inches'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'cm2inches');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'cm2inches');
                    case 'cm2px'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'cm2px');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'cm2px');                   
                    case 'cm2rel'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'cm2rel');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'cm2rel');               
                    case 'rel2cm'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'rel2cm');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'rel2cm');                  
                    case 'px2rel'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'px2rel');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'px2rel');                    
                    case 'rel2px'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'rel2px');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'rel2px');                  
                    case 'px2cm'
                        scaled(r, [1, 2]) = obj.ScalePoint(rect(r, [1, 2]), 'px2cm');
                        scaled(r, [3, 4]) = obj.ScalePoint(rect(r, [3, 4]), 'px2cm');                  
                    otherwise 
                        msg{1} = 'Unknown operation. Supported operations are:';
                        msg{2} = 'inches2cm, cm2inches, cm2px, cm2rel, rel2cm, px2rel, rel2px, px2cm';
                        error('%s\n', msg{:})
                end   
            end
        end
        
        function rect = CentreRect(~, rect)
            x = (fixedRect(2) + fixedRect(4) - rect(2) - rect(4)) / 2;
            y = (fixedRect(1) + fixedRect(3) - rect(1) - rect(3)) / 2;
            rect(2) = rect(2) + y;
            rect(4) = rect(4) + y;
            rect(1) = rect(1) + x;
            rect(3) = rect(3) + x;
        end
        
        function val = MagnifyRect(~, rect, scalingFactor)
            % find centre
            x = (rect(1) + rect(3)) / 2;
            y = (rect(2) + rect(4)) / 2;
            % subtract centre
            rectTmp = [rect(1) - x, rect(2) - y, rect(3) - x, rect(4) - y];
            % scale
            rectTmp = rectTmp * scalingFactor;
            % add centre back again
            val = [rectTmp(1) + x, rectTmp(2) + y, rectTmp(3) + x,...
                rectTmp(4) + y];
        end
        
        function [x, y] = DrawingCentre(obj)
            % if DrawingSize property is empty, this is probably because
            % the monitor size hasn't been set, or the window is not open,
            % or both. In this case return x and y as empty and throw a
            % warning
            if isempty(obj.DrawingSize)
                x = [];
                y = [];
                warning('DrawingCentre property is not available until MonitorSize has been set.')
                return
            end
            x = obj.DrawingSize(1) / 2;
            y = obj.DrawingSize(2) / 2;
        end
            
        function UpdateScaling(obj)
%             % if screen is not open, or monitor size has not been set, we 
%             % can't calculate scaling params, so note this and return
%             if ~obj.WindowOpen || isempty(obj.prMonitorSize)
%                 obj.prScalingValid = false;
%                 return
%             end
            % if screen is not open, or monitor size has not been set, we 
            % can't calculate scaling params, so note this and return
            if isempty(obj.MonitorNumber) || isempty(obj.prMonitorSize)
                obj.prScalingValid = false;
                return
            end

            % get resolution 
            res = Screen('Rect', obj.MonitorNumber);
            switch obj.WindowMode
                case {'fullscreen', 'monoscreenmode'}
                    % in either case the resolution of the drawing pane is
                    % that of the monitor 
                    res = res([3, 4]);
                    size_monitor = obj.MonitorSize;
                case 'borderless'
                    % here the resolution is that of the borderless window
                    % itself
                    [res, size_monitor] = obj.CalculateBorderlessDimensions;
                    obj.prBorderlessDimensions = size_monitor;
            end
            % calculate params
            obj.prCmPerPx = size_monitor ./ res;
            obj.prPxPerCm = res ./ size_monitor;
            obj.prScalingValid = true;
            % log
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'scaling',...
                'cm_per_px',    obj.prCmPerPx,...
                'px_per_cm',    obj.prPxPerCm);
        end
        
        function SetMonitorDiagonal(obj, diagCm, xRatio, yRatio, units)
            % calculate monitor width and height from diagonal and aspect
            % ratio
            
            % do unit conversion if necessary
            if ~exist('units', 'var') || isempty(units)
                units = 'cm';
            end
            if strcmpi(units, 'inches')
                diagCm = obj.ScaleValue(diagCm, 'inches2cm');
            elseif ~strcmpi(units, 'cm')
                error('Units must be cm or inches.')
            end
                
            % calculate
            h = (diagCm * yRatio) / sqrt((xRatio ^ 2) + (yRatio ^ 2));
            w = (xRatio / yRatio) * h;
            obj.prMonitorSize = [w, h];
            obj.UpdateScaling
        end
        
        function [res, size_monitor] = CalculateBorderlessDimensions(obj)
            
            if isempty(obj.BorderlessWindowPosition)
                % this shouldn't happen but just in case
                error('When DrawMode is ''borderless'' you must set the BorderelessWindowPosition property before scaling can be calculcated.')
            end
            
            res = obj.BorderlessWindowPosition([3, 4]) -...
                obj.BorderlessWindowPosition([1, 2]);       
            
            % calculate monitor size, by scaling the MonitorSize property
            % by the ratio of the width and height of the window to that of
            % the monitor
            rect_window = obj.BorderlessWindowPosition;
            w_window = rect_window(3) - rect_window(1);
            h_window = rect_window(4) - rect_window(2);
            % get fullscreen resolution
            res_monitor = Screen('Rect', obj.prMonitorNumber);
            % scale
            xscale = w_window / res_monitor(3);
            yscale = h_window / res_monitor(4);
            % apply to monitor size
            size_monitor = obj.MonitorSize .* [xscale, yscale];     
            
        end
        
        % screen/window
        function OpenWindow(obj)
            
            % check screen is not already open
            if obj.prWindowOpen
                error('Window already open.')
            end
            % check that a monitor size has been set
            if isempty(obj.prMonitorSize)
                error('Cannot open a window until the MonitorSize property has been set.')
            end
            
            % Restore the caller's window settings on close or failed setup.
            obj.prWindowPriority = Priority;
            obj.prWindowVRAM = Screen('Preference', 'ConserveVRAM');
            try
                obj.openPresentationWindows
            catch err
                % An error may occur after only one of the windows opened.
                obj.releaseWindows
                rethrow(err)
            end
        end
    end

    methods (Access = private)

        function openPresentationWindows(obj)
        % Open one main window, one draw pane and one preview.

            if obj.prDoComposite
                % if compositing, we need to share OpenGL contexts across
                % windows
                Screen('Preference', 'ConserveVRAM', 256);
            elseif obj.prDoSchematic
                % todo
            end
            
            % open windows
            
                obj.Echo('Opening window...\n')

%                 % open main window. Optionally support MonoScreenMode, which
%                 % opens a full resolution frame buffer but draws it at a
%                 % redcued size (.MonoScreenResolution)
%                 bgCol = obj.COL_TE_PURPLE;     
%                 switch obj.WindowMode
%                     case 'fullscreen'
%                         % open fullscreen 
%                         obj.prWindowPtr = Screen('OpenWindow',...
%                             obj.prMonitorNumber, bgCol, [], [], [], [],...
%                             obj.CONST_MULTISAMPLE);
%                     case 'monoscreenmode'
%                         % open with panelfitter mode, to present a smaller
%                         % preview window when only one monitor is being used
%                         fullScreenRect = Screen('Rect', obj.prMonitorNumber);
%                         obj.prWindowPtr = PsychImaging('OpenWindow',...
%                             obj.prMonitorNumber, bgCol,...
%                             [0, 0, obj.MonoScreenResolution], [],...
%                             [], [], obj.CONST_MULTISAMPLE, [], [], fullScreenRect);
%                         % set preview monitor number to same screen as main
%                         % window
%                         obj.prPreviewMonitorNumber = obj.prMonitorNumber;      
%                     case 'borderless'
%                         % this code is longer, so has its own method
%                         obj.OpenBorderlessWindow
%                 end
                bgCol = obj.COL_TE_PURPLE;     
                switch obj.MonoScreenMode
                    case false
                        % open fullscreen 
                        obj.prWindowPtr = Screen('OpenWindow',...
                            obj.prMonitorNumber, bgCol, [], [], [], [],...
                            obj.CONST_MULTISAMPLE);
                    case true
                        % open with panelfitter mode, to present a smaller
                        % preview window when only one monitor is being used
                        fullScreenRect = Screen('Rect', obj.prMonitorNumber);
                        obj.prWindowPtr = PsychImaging('OpenWindow',...
                            obj.prMonitorNumber, bgCol,...
                            [0, 0, obj.MonoScreenResolution], [],...
                            [], [], obj.CONST_MULTISAMPLE, [], [], fullScreenRect);
                        % set preview monitor number to same screen as main
                        % window
                        obj.prPreviewMonitorNumber = obj.prMonitorNumber;                    
                end

                % enable support for fast offscreen windows (for quick context
                % shifting between textures)
                PsychImaging('PrepareConfiguration');
                PsychImaging('AddTask', 'General', 'UseFastOffscreenWindows'); 

                % turn on alpha blending 
                Screen('BlendFunction', obj.prWindowPtr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
                    obj.CONST_ALPHA_BLEND_FACTOR_DEST);

                % flag window as open
                obj.prWindowOpen = true;
            
                % open offscreen window
                obj.OpenDrawPane

                % open preview
                obj.OpenPreview   
            
            % init standard layers
            obj.InitialiseLayers

            % init a texture to store drawing contents are each refresh
            obj.CurrentDrawing = Screen('OpenOffscreenWindow',...
                obj.prWindowPtr, [], [], [], [], obj.CONST_MULTISAMPLE);
            
%             % init a texture to use whilst compositing (due to limitations
%             % on drawing multisampled textures into windows) 
%             rect_comp = Screen('Rect', obj.ptr);
%             obj.prCompBuffer = Screen('OpenOffscreenWindow',...
%                 obj.prWindowPtr, [], rect_comp, [], [], []);
%             Screen('BlendFunction', obj.prCompBuffer, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
%                 obj.CONST_ALPHA_BLEND_FACTOR_DEST);
            
            % show splash screen on main window
            imgSplash = imread(obj.CONST_PATH_SPLASH);
            texSplash = Screen('MakeTexture', obj.prWindowPtr, imgSplash);
            Screen('DrawTexture', obj.prLayers('logo').ptr, texSplash);
            Screen('Close', texSplash)
            obj.RefreshDisplay            
            
            % init calibration texture
            obj.initCalibTexture
            obj.DrawCalibrationResults
            
            % set CPU priority
            topPriorityLevel = MaxPriority(obj.prWindowPtr);
            Priority(topPriorityLevel);
            
            % set default font
            Screen('TextFont', obj.ptr, 'Menlo');
            
            % tell the eye tracker class the window ptr, so that it can get
            % mouse coords if the eye tracker type is set to mouse
            if strcmpi(obj.EyeTracker.TrackerType, 'mouse')
                obj.EyeTracker.MouseWindowPtr = obj.prWindowPtr;
            end
            
            % prepare internal stim
            obj.prepareInternalStim;

            % Recreate only previously prepared task media, after both windows
            % exist. Internal stimuli have already been prepared above.
            stimuli = obj.Stim.Items;
            for k = 1:numel(obj.prPrepareOnOpen)
                stim = obj.prPrepareOnOpen{k};
                if isempty(stim) || ~isvalid(stim) || stim.Prepared, continue, end
                % A task may have removed or reordered stimuli while closed.
                if (k <= numel(stimuli) && stimuli{k} == stim) || ...
                        ~isempty(obj.Stim.LookupIndex(stim))
                    obj.PrepareStim(stim)
                end
            end
            obj.prPrepareOnOpen = {};
            
            % set the background colour and draw it
            obj.prLayers('logo').drawOnWindow = false;
            obj.prLayers('logo').drawOnPreview = false;
            Screen('FillRect', obj.prWindowPtr, obj.BackColour)
            obj.DrawBackColour
            obj.RefreshDisplay;
            
            obj.Echo('Task Engine window ready.\n')
            
        end        
        
    end

    methods

        function CloseWindow(obj)
            % check window is open
            if ~obj.prWindowOpen
                error('Window not open.')
            end
            % can't close window when a session is active
            if obj.prSessionStarted
                error('Cannot close window whilst session is active.')
            end
            obj.StopTiming()
            obj.releaseWindows
        end

        function ReopenWindow(obj)
            
            % check window is open
            if ~obj.prWindowOpen
                error('Window not open.')
            end
            
            obj.CloseWindow
            obj.OpenWindow
            obj.RefreshDisplay
        end

        function OpenDrawPane(obj)
            if obj.prDrawPaneOpen
                error('Draw pane already open.')
            end
            % open offscreen window for drawing to. if window limits are
            % enabled, scale this accordingly
            obj.UpdateScaling
            if obj.prWindowLimitEnabled
                % window limits are enabled, and the WindowLimitSize
                % property takes precedence
                res = [0, 0, round(obj.WindowLimitSize .* obj.prPxPerCm)];
            elseif strcmpi(obj.WindowMode, 'borderless')
                % borderless drawing mode, adjust the already-set 
                % MonitorSize property according to the
                % BorderlessWindowPosition property (essentially, scaling
                % it down)
                res = [0, 0, obj.CalculateBorderlessDimensions];
                
            else
                res = [];                   % default to fullscreen
            end
            % open offscreen window
            obj.ptr = Screen('OpenOffscreenWindow',...
                obj.prWindowPtr, obj.prBackColour, res);
            obj.prDrawPaneOpen = true;
            % turn on alpha blending 
            Screen('BlendFunction', obj.ptr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
                obj.CONST_ALPHA_BLEND_FACTOR_DEST);             
        end

        function CloseDrawPane(obj)
            % check window is open
            if ~obj.prDrawPaneOpen
                error('Draw pane not open.')
            end
            % can't close  when a session is active
            if obj.prSessionStarted
                error('Cannot close draw pane whilst session is active.')
            end            
            % close offscreen window
            Screen('Close', obj.ptr);
            obj.prDrawPaneOpen = false;
            % erase drawing pointer 
            obj.ptr = [];
        end
        
        function ReopenDrawPane(obj)
            % The layers and preview depend on the new drawing dimensions.
            obj.ReopenWindow
        end

        function OpenPreview(obj)
            % check window is open
            if obj.prPreviewWindowOpen
                error('Preview window already open.')
            end
            % prepare preview in window setting
            if obj.prPreviewInWindow 
                opt_windowOption = kPsychGUIWindow; 
            else
                opt_windowOption = [];
            end         
            % get preview position from preset
            if strcmpi(obj.WindowMode, 'borderless')
                % position presets don't work in borderless mode (at least
                % on linux where one window is spanned across monitors), so
                % use the explicit position set for this mode
                obj.prPreviewPosition = obj.BorderlessPreviewPosition;
            else
                % otherwise use the preset
                obj.prPreviewPosition = obj.WindowPositionFromPreset(...
                    obj.prPreviewPositionPreset, obj.prPreviewScale, 'monitor');
            end
            % open
            if strcmpi(obj.WindowMode, 'borderless')
                [mw, mh] = teWidthHeightFromRect([0, 0, obj.prBorderlessDimensions]);
                res_monitor = [0, 0, obj.ScalePoint([mw, mh], 'cm2px')];
            else
                res_monitor = Screen('Rect', obj.MonitorNumber);
            end
            opt_pixelSize = [];
            opt_numBuffers = 2;
            opt_stereoMode = 0;
            opt_multiSample = [];
            opt_imagingMode = [];
            opt_clientRect = res_monitor;
            obj.prPreviewPtr = Screen('OpenWindow',...
                obj.prPreviewMonitorNumber,...
                obj.BackColour,...
                obj.prPreviewPosition,...
                opt_pixelSize,...
                opt_numBuffers,...
                opt_stereoMode,...
                opt_multiSample,...
                opt_imagingMode,...
                opt_windowOption,...
                opt_clientRect);   
            
%             obj.prPreviewPtr = Screen('OpenWindow', 0, [], obj.prPreviewPosition);
%             obj.prPreviewPtr = Screen('OpenWindow', obj.prPreviewMonitorNumber,...
%                 obj.BackColour, obj.prPreviewPosition, [], 2, 0, [],...
%                 [], windowOption, [0, 0, obj.Resolution]);    
            % turn on alpha blending 
            Screen('BlendFunction', obj.prPreviewPtr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
                obj.CONST_ALPHA_BLEND_FACTOR_DEST); 
            % draw BG colour
            Screen('FillRect', obj.ptr, obj.prBackColour);
            obj.prPreviewWindowOpen = true;
        end
        
        function ClosePreview(obj)
            % check window is open
            if ~obj.prPreviewWindowOpen
                error('Preview window not open.')
            end
            % can't close  when a session is active
            if obj.prSessionStarted
                error('Cannot close draw pane whilst session is active.')
            end           
            try
                % close preview window
                Screen('Close', obj.prPreviewPtr)
                obj.prPreviewWindowOpen = false;
                obj.prPreviewPtr = [];
            catch ERR
                warning(ERR.identifier,...
                    'Error whilst closing preview window:\n%s',...
                    ERR.message)
            end
        end
        
        function ReopenPreview(obj)
            obj.ReopenWindow
        end
        
        function OpenBorderlessWindow(obj)
            
            % ensure we have a valid position
            if isempty(obj.BorderlessWindowPosition) ||...
                    isempty(obj.BorderlessPreviewPosition)
                error('You must set the BorderlessWindowPosition and BorderlessPreviewPosition properties to a valid rect in pixels before opening a window with WindowMode set to ''borderless''.')
            end
            
            % open 
            obj.prWindowPtr = Screen('OpenWindow', obj.prMonitorNumber,...
                obj.COL_TE_PURPLE, obj.BorderlessWindowPosition, [], [], [],...
                obj.CONST_MULTISAMPLE);            
            
        end
        
        % stim
        function LoadStim(obj, file, name, task)
            
            % if file is empty, it probably means that an incorrect key was
            % used to refer to a path in a collection - so throw an error
            if isempty(file)
                error('Path not found.')
            end
            
            % if a task has been specified, then tag the stimuli that we
            % load with a reference to that task. 
            if ~exist('task', 'var') || isempty(task)
                task = [];
                taskPath = [];
            else
                % ensure task exists
                if ~ismember(task, obj.Tasks.Keys)
                    error('Specified task ''%s'' does not exist.', task)
                end
                % get task path, to allow specifying filenames that are
                % relative to the task folder
                taskPath = obj.Tasks(task).Path;
                % notify
                teEcho('\tLoading %s stimuli [%s]...\n', task, file);
            end
            
            % if the path is relative (to either task or pwd) then convert
            % to absolute path. We want to store absolute paths, but
            % relative paths make for cleaner code in scripts
            if ~isAbsPath(file)
                % first try relative to pwd
                file = rel2abs(file);
                if ~exist(file, 'dir') && ~exist(file, 'file')
                    % now try relative to task
                    file = rel2abs(file, taskPath);
                end
            end
            
            % determine file or folder
            isFolder = exist(file, 'dir');
            isFile = ~isFolder && exist(file, 'file');
            % check path exists
            if ~isFile && ~isFolder
                error('Path ''%s'' not found.', file)
            end
            
            % search for files
            d = dir(file);
            if isempty(d)
                error('No files found matching the pattern: %s',...
                    file)         
            end
            % check that files match supported types, remove if not
            [~, ~, ext] = cellfun(@fileparts, {d.name}, 'uniform', false);
            ext = cellfun(@(x) upper(x(2:end)), ext, 'uniform', false);
            supported = cellfun(@(x)...
                ismember(x, obj.CONST_SUPPORTED_STIM_FORMATS), ext);
            d(~supported) = [];
            % if not files match, throw an error
            if isempty(d), error('No supported file types found.'), end
            numFiles = length(d);
            
            % each stim has a name. This can be specified when loaded, or
            % we can set it from the filename
            if ~exist('name', 'var') || isempty(name)          
                generateName = true;
            else
                % ensure that name is char
                if ~ischar(name) || ~isvector(name) 
                    error('''name'' must be char.')
                end
                generateName = false;
            end
            
            % if more than one file being added, flag to append suffix to
            % name (e.g. 'stim001')
            suffixName = numFiles > 1;
            
            % loop through files and add
            for f = 1:numFiles
                % build path
                if isFolder
                    fileToAdd = fullfile(file, d(f).name);
                else
                    fileToAdd = file;
                end
                % if needed, generate a unique name
                if generateName
                    nameToAdd = d(f).name;
                elseif suffixName
                    nameToAdd = sprintf('%s%.3d', name, f);
                else
                    nameToAdd = name;
                end
                
                % add stimulus to collection
                try
                    obj.Stim.AddItem(teStim(fileToAdd, task), nameToAdd);
                catch ERR_loadStim
                    switch ERR_loadStim.message
                        case 'Keys must be unique.'
                            error('Cannot load a stimulus with the same name as an existing (already loaded) stimulus: %s',...
                                nameToAdd)
                        otherwise
                            rethrow(ERR_loadStim)
                    end
                end
%                 if isempty(task)
%                     teEcho('\t- %s\n', fileToAdd);
%                 else
%                     teEcho('\t- %s -> [%s]\n', fileToAdd, task);
%                 end
            end
            
        end    
        
        function PrepareStim(obj, stim)
            if ischar(stim)
                stim = obj.Stim(stim);
            end            
            % check whether multiple stim were returned
            if ~iscell(stim) 
                % take single stim and put into cell array
                allStim = {stim};
            else
                % put multiple stim into cell array
                allStim = stim;
            end
            if isempty(allStim)
                error('Stimulus not found.')
            end
            numToPrepare = length(allStim);
            for s = 1:numToPrepare
                tic
                stim = allStim{s};
                if ~isa(stim, 'teStim')
                    error('stim argument must be a stimulus name or teStim instance.')
                end
                if ~stim.Loaded
                    error('Stim not loaded.')
                end
                if ~obj.WindowOpen
                    error('Window not open.')
                end
                switch stim.Type
                    case 'IMAGE'
                        
                        % make texture
                        texPtr_main = Screen('MakeTexture', obj.prWindowPtr,...
                            stim.ImageData);
                        if obj.prDoSchematic
                            % create texture for preview window
                            texPtr_preview = Screen('MakeTexture', obj.prPreviewPtr,...
                                stim.ImageData);
                        else
                            texPtr_preview = nan;
                        end
                        % update flags
                        stim.SetPrepared(texPtr_main, texPtr_preview);
                        
                    case 'MOVIE'
                        
                        % open movie in PTB
                        movPtr = Screen('OpenMovie', obj.prWindowPtr,...
                            stim.Filename);            
%                         movPtr = Screen('OpenMovie', obj.prWindowPtr,...
%                             stim.Filename, 4);
                        % get first frame
                        Screen('SetMovieTimeIndex', movPtr, 0);
                        texPtr_main = Screen('GetMovieImage', obj.prWindowPtr,...
                            movPtr);
                        if stim.TexturePtr == -1
                            error('Could not get first frame from movie')
                        end
                        if obj.prDoSchematic
                            % create texture for preview window
                            texPtr_preview = Screen('GetMovieImage', obj.prPreviewPtr,...
                            movPtr);
                        else
                            texPtr_preview = nan;
                        end       
                        stim.MoviePtr = movPtr;
                        stim.SetPrepared(texPtr_main, texPtr_preview);
                    case 'SOUND'     
                        
                        % open movie in PTB
                        sndPtr = Screen('OpenMovie', obj.prWindowPtr,...
                            stim.Filename);
                        stim.SetPrepared(sndPtr);
                        % get first frame
                        Screen('SetMovieTimeIndex', stim.SoundPtr, 0);
                        
                    case 'SHORTSOUND'
                        
                        stim.SoundBufferPtr = PsychPortAudio('CreateBuffer',...
                            obj.prSoundDevicePtr, stim.SoundData);
                        stim.SetPrepared(sndPtr);       
                        
                    otherwise
                        error('Not yet implemented!')
                end
                % update last touched time
                stim.LastTouched = teGetSecs;  
                % log
                obj.AddLog('source', 'presenter', 'topic',...
                    'stim', 'data', sprintf('Prepared %s', stim.Filename)) 
                if obj.FullDebugOutput
                    teEcho('Debug: spent %.0fms making texture for %s\n', toc * 1000, stim.Filename);                
                end                
            end
        end
        
        function PlayStim(obj, stim, restart)
            % PlayStim(stim) retriggers GStreamer sounds from the beginning.
            % Movies retain their CurrentTime, preserving pause/resume.
            % PlayStim(stim, false) explicitly resumes from CurrentTime;
            % PlayStim(stim, true) explicitly restarts a sound or movie.
            % PsychPortAudio SHORTSOUND playback is unchanged.
            % todo - allow multiple stim
            if ischar(stim)
                stim = obj.Stim(stim);
            end
            if ~isa(stim, 'teStim')
                error('stim argument must be a stimulus name or teStim instance.')
            end
            if nargin < 3
                restart = stim.isSound;
            elseif ~islogical(restart) || ~isscalar(restart)
                error('tePresenter:InvalidRestart', 'restart must be a logical scalar.')
            end
            if ~stim.Loaded
                error('Stim not loaded.')
            end
            if ~stim.Prepared
                obj.PrepareStim(stim)
                if ~stim.Prepared
                    error('Stim not prepared - tried to prepare but failed.')
                end
            end
            if ~obj.WindowOpen
                error('Window not open.')
            end
            % set volume, if in silent mode then set volume to 0
            if obj.FullDebugOutput
                teEcho('[tePresenter.PlayStim]: Starting to play stimulus %s\n', stim.Filename);
            end
            if obj.SilentMode
                vol = 0;
            else
                vol = stim.Volume;
            end            
            % A trigger must not reuse the playback position cached by
            % RefreshDisplay, even if the sound reached EOF without StopStim
            % or was closed/reopened. Keep the cache and backend in sync.
            if restart && (stim.isSound || stim.isMovie)
                stim.CurrentTime = 0;
            end
            % start playing, according to stim type
            switch stim.Type
                case 'IMAGE'
                    error('Cannot play an image.')
                case 'MOVIE'
                    % set PTB movie time to match stim current time
                    Screen('SetMovieTimeIndex', stim.MoviePtr,...
                        stim.prCurrentTime);
                    % get a new frame (since the time has changed)
                    obj.UpdateMovieStimulus(stim)
                    % start playing
                    Screen('PlayMovie', stim.MoviePtr, stim.PlaybackRate,...
                        double(stim.Loop), vol);
                    stim.SetPlaying
                    % set flag in collection for fast lookup of currently
                    % playing movies by the presenter. Note that if the
                    % teStim was passed directly to this method, it may not
                    % exist in the stim collection, in which case we can't
                    % do this. 
                    idx = obj.Stim.LookupIndex(stim);
                    if ~isempty(idx)
                        obj.Stim.Playing{idx} = true;
                    end
                    % update last touched time
                    stim.LastTouched = teGetSecs;
                    
                case 'SOUND'
                    % start playing
                    Screen('SetMovieTimeIndex', stim.SoundPtr,...
                        stim.prCurrentTime);
                    Screen('PlayMovie', stim.SoundPtr, stim.PlaybackRate,...
                        double(stim.Loop), vol);
                    stim.SetPlaying     
                    % set flag in collection for fast lookup of currently
                    % playing sounds by the presenter
                    idx = obj.Stim.LookupIndex(stim);
                    obj.Stim.Playing{idx} = true;      
                    
                case 'SHORTSOUND'
                    % either play sound now, or add to buffer to play at
                    % next refresh
                    if strcmpi(stim.SoundMode, 'immediate')
                        % fill device buffer from stim buffer
                        PsychPortAudio('FillBuffer', obj.prSoundDevicePtr,...
                            stim.SoundBufferPtr);  
                        % play
                        PsychPortAudio('Start', obj.prSoundDevicePtr);
                        stim.SetPlaying
                    else
                        % add to sound buffer
                        obj.prSoundBuffer(obj.prSoundBufferIdx) =...
                            stim.Sound;
                        obj.prSoundBufferStim(obj.prSoundBufferIdx) =...
                            stim;
                        obj.prSoundBufferIdx = obj.SoundBufferIdx + 1;
                    end
                    
            end
            % log
            obj.AddLog('source', 'presenter', 'topic',...
                'stim', 'data', sprintf('Started %s', stim.Filename))                  
        end
        
        function StopStim(obj, stim)
            % check input arg, look up stim if char
            if ischar(stim)
                stim = obj.Stim(stim);
                if isempty(stim)
                    error('Stim not found.')
                end
            end            
            % check stim
            if ~isa(stim, 'teStim')
                error('stim argument must be a stimulus name or teStim instance.')
            end            
            switch stim.Type
                case {'MOVIE', 'SOUND'}
                    if ~stim.Playing
                        warning('Stim %s not playing.', stim.Name)
                        return
                    end
                    % stop movie in PTB
                    if stim.isMovie
                        ptrToStop = stim.MoviePtr;
                    elseif stim.isSound
                        ptrToStop = stim.SoundPtr;
                    end
%                           
%                     % if not looping, set time back to zero
%                     if ~stim.Loop
%                         stim.CurrentTime = 0;
%                         Screen('SetMovieTimeIndex', ptrToStop, stim.CurrentTime);
%                         % if this is a movie, after setting the time back
%                         % to zero, get the frame at time zero so there is a
%                         % texture ptr available if someone tries to draw it
%                         % before pulling a new frame
%                         if stim.isMovie
%                             stim.TexturePtr = Screen('GetMovieImage',...
%                                 obj.prWindowPtr, stim.MoviePtr);
%                         end
%                         if stim.TexturePtr == -1
%                             error('Could not get first frame from movie')
%                         end                        
%                     end
                    
                    if obj.FullDebugOutput
                        teEcho('Attempting to stop movie...');
                    end
                    
                    Screen('PlayMovie', ptrToStop, 0);
                    stim.SetStopped
                    
                    if obj.FullDebugOutput
                        teEcho('success.\n');
                    end
                    
                    % set flag in collection for fast lookup of currently
                    % playing movies by the presenter
                    idx = obj.Stim.LookupIndex(stim);
                    obj.Stim.Playing{idx} = false;                     
                    % update last touched time
                    stim.LastTouched = teGetSecs;                        
                otherwise
                    warning('Not yet implemented - %s!', stim.Name)
                    % TODO - implement for sounds
            end
            % log
            obj.AddLog('source', 'presenter', 'topic',...
                'stim', 'data', sprintf('Stopped %s', stim.Filename))                  
            
        end
        
        function CloseStim(obj, stim)
            % check input arg, look up stim if char
            if ischar(stim)
                stim = obj.Stim(stim);
                if isempty(stim)
                    error('Stim not found.')
                end
            end            
            % check stim
            if ~isa(stim, 'teStim')
                error('stim argument must be a stimulus name or teStim instance.')
            end            
            switch stim.Type
                case {'MOVIE', 'SOUND'}
                    if stim.Playing, obj.StopStim(stim); end
                    % clear frame texture
                    if stim.TexturePtr > 0
                        Screen('Close', stim.TexturePtr)
                        stim.TexturePtr = nan;
                    end
                    if stim.PreviewTexturePtr > 0
                        Screen('Close', stim.PreviewTexturePtr)
                        stim.PreviewTexturePtr = nan;
                    end
                    % close movie
                    if stim.Prepared 
                        if stim.isMovie
                            ptrToClose = stim.MoviePtr;
                        elseif stim.isSound
                            ptrToClose = stim.SoundPtr;
                        end
                        Screen('CloseMovie', ptrToClose)
                        stim.MoviePtr = nan;
                        stim.SetClosed;
                    end
                    % update last touched time
                    stim.LastTouched = teGetSecs;         
                case 'IMAGE'
                otherwise
                    error('Not yet implemented!')
                    % TODO - implement for sounds
            end      
            % log
            obj.AddLog('source', 'presenter', 'topic',...
                'stim', 'data', sprintf('Closed %s', stim.Filename))                  
        end
            
        function ClearStim(obj)
            obj.Stim.Clear
            obj.prPrepareOnOpen = {};
        end
        
        function StopAllStim(obj)
            for i = 1:obj.Stim.Count
                obj.StopStim(obj.Stim(i));
            end
        end
        
        function PlayAuditoryAttentionGetter(obj)
        % selects a random auditory attention getter and plays it
        
            % play
            snd = obj.Stim.LookupRandom('Key', 'snd_att_get*');
            obj.PlayStim(snd);
            % send event
            obj.SendRegisteredEvent('ATTENTION_GETTER_AUDITORY');
            
        end
        
        function PlayVisualAttentionGetter(obj)
        % plays a visual attention getter - for now this is a fixation
        
            % if eye tracker is valid, make this a gaze contingent
            % fixation, otherwise the experimenter will have to press Tab
            % when the subject is looking
            if obj.EyeTracker.Valid
                teFixation(obj, 'useeyetracker', true);
            else 
                teFixation(obj);
            end
            obj.KeyFlush;
            obj.KeyUpdate;
            
        end 
        
        function LightPatchOn(obj, flips)
        % first check that the light patch is enabled. If not, throw a
        % warning and exit. Otherwise, check whether the light patch is
        % already on. If it is, then reset it's auto off timer to the
        % current time. Otherwise, switch it on and log the current time to
        % enable auto off in future
        
            % check enabled
            if ~obj.LightPatchEnabled
                warning('Light patch not enabled, set LightPatchEnabled to true before calling this method.')
                return
            end
            
            % An explicit pulse counts participant flips, including the next.
            % The no-argument form retains the historical time-based timeout.
            if nargin == 2
                validateattributes(flips, {'double'}, {'scalar','integer','positive','finite'})
                obj.prPatchFlips = flips;
            else
                obj.prPatchFlips = nan;
            end

            % check status
            if obj.LightPatchStatus
                % already on, reset timer
                obj.prLightPatchOnset = teGetSecs;
                
            else 
                % off, switch on and log time
                obj.prLightPatchOnset = teGetSecs;
                obj.prLightPatchStatus = true;
                obj.DrawLightPatch
                obj.prLayers('light_patch').drawOnWindow = true;
                obj.prLayers('light_patch').drawOnPreview = true;
                % log
                obj.AddLog(...
                    'source',       'presenter',...
                    'topic',        'lightpatch',...
                    'data',         true);
            end
            
        end
            
        % eye tracker
        function ETGetEyesAndCalibrate(obj)
            if isa(obj.EyeTracker, 'teEyeTracker_replay')
                return
            end
            
            % temp disable "NOT LOOKING" message so that it doesn't
            % interfere with calibration results on preview window. Store
            % this setting in a variable to reapply at the end of the
            % method
            oldDrawGazeOffscreenMessage = obj.DrawGazeOffscreenMessage;
            obj.DrawGazeOffscreenMessage =false;
            
            % don't run if using mouse
            if strcmpi(obj.EyeTracker.TrackerType, 'mouse') ||...
                    strcmpi(obj.EyeTracker.TrackerType, 'keyboard') ||...
                    ~obj.EyeTracker.Valid
                return
            end
            
            teTitle('Get eyes and calibrate:\n\n');
            obj.DrawCalibOnPreview = true;
            obj.KeyFlush        
            % get eyes
            state = 1;
            while state ~= 3
                switch state
                    case 1
                        
                        % get eyes
                        teEcho('Centre participant in trackbox, press %s to move on to calibration\n',...
                            obj.KB_MOVEON);
                        obj.ETGetEyes
                        if obj.KeyPressed(obj.KB_MOVEON)
                            % move on to calibration
                            state = 2;
                            obj.KeyFlush
                        elseif obj.KeyPressed(obj.KB_MOVEBACK)
                            break
                        end
                        
                    case 2
                        
                        % calibrate                      
                        teEcho('Calibrating, press %s to accept and move on, %s to go back to get eyes\n',...
                            obj.KB_MOVEON, obj.KB_MOVEBACK);                        
                        calibAccepted = obj.ETCalibrate;
                        if obj.KeyPressed(obj.KB_MOVEBACK)
                            % move back
                            state = 1;
                            obj.KeyFlush
                        elseif obj.KeyPressed(obj.KB_MOVEON) || calibAccepted
                            % move on
                            state = 3;
                            obj.KeyFlush
                        end
                        
                end
            end
            teEcho('Exiting calibration.');
            teLine
            obj.DrawCalibOnPreview = false;
            obj.CalibRequested = false;
            
            % restore setting for drawing "NOT LOOKING" message to whatever
            % it previously was
            obj.DrawGazeOffscreenMessage = oldDrawGazeOffscreenMessage;
            
        end
        
        function ETGetEyes(obj)
            if isa(obj.EyeTracker, 'teEyeTracker_replay')
                return
            end
            if ~obj.EyeTracker.Valid
                warning('Cannot get eyes when eye tracker is missing or not in a valid state.')
                return
            end
            if strcmpi(obj.EyeTracker.TrackerType, 'mouse')
                warning('Cannot get eyes when TrackerType is set to ''mouse''')
                return
            end
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_calibration',...
                'data',         'geteyes_onset');            
            % don't draw calib points, which may still be active from a
            % previous calibration that was cancelled to return to get eyes
            obj.prLayers('et_calib_point').drawOnWindow = false;
            obj.prLayers('et_calib_point').drawOnPreview = false;            
            % draw et face
            obj.DrawETFaceOnMainWindow = true;
            % prepare movie
            stim = obj.Stim('et_video');
            obj.PrepareStim(stim)
            obj.PlayStim(stim)
            obj.BackColour = [0, 0, 0];
            % loop until move on key is pressed
            obj.KeyFlush
            while ~obj.KeyPressed(obj.KB_MOVEON) &&...
                    ~obj.KeyPressed(obj.KB_MOVEBACK)
                obj.DrawStim(stim)
                obj.RefreshDisplay;
            end
            obj.StopStim(stim)
            obj.DrawETFaceOnMainWindow = false;
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_calibration',...
                'data',         'geteyes_offset');               
        end
                
        function calibHappy = ETCalibrate(obj)
            if isa(obj.EyeTracker, 'teEyeTracker_replay')
                calibHappy = true;
                return
            end
            
            if ~obj.EyeTracker.Valid
                error('Eye tracker not in valid state.')
            end
   
            onset = teGetSecs;
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_full_calibration',...
                'data',         'calib_onset');  
            
            % message user
            teTitle('Eye tracker calibration:\n\n');
            msg{1} = 'The eye tracker will first measure all calibration points and compute';
            msg{2} = 'an initial calibration. Any points that fail to meet accuracy and precision';
            msg{3} = 'criteria will be retried automatically. This will continue until either all';
            msg{4} = 'points are valid, or until you choose to accept the current calibration and';
            msg{5} = 'move on.';
            teEcho('%s\n', msg{:});
            
            % set BG colour and window limit border to same colour, store
            % current colours to restore afterwards
            old_bgCol = obj.BackColour; 
            old_wlCol = obj.WindowLimitBorderColour;
            obj.BackColour = obj.ETCalibBackgroundColour;
            obj.WindowLimitBorderColour = obj.ETCalibBackgroundColour;
            
            % make calibration layer visible
            obj.prLayers('et_calib_point').drawOnWindow = true;
            obj.prLayers('et_calib_point').drawOnPreview = true;
            obj.prLayers('et_calib').drawOnPreview = true;
            
            % clear calib results drawing 
            obj.ClearLayer('et_calib');
            
            % define calib points and schedule, and randomise the order
            obj.prETCalibDef = [...
                                    0.1,    0.1;    ...
                                    0.9,    0.1;    ...
                                    0.5,    0.5;    ...
                                    0.1,    0.9;    ...
                                    0.9,    0.9     ];
                                
            obj.prETCalibDef =...
                obj.prETCalibDef(randperm(size(obj.prETCalibDef, 1)), :);
            
            % create a calibration point object and run the schedule
            calibHappy = false;
            while ~calibHappy
                
                pt = teCalibrationPoint_eyeTracker(...
                    obj, obj.prETCalibDef, obj.EyeTracker);
                [suc, oc] = pt.RunSchedule;
                
                if ~suc
                    
                    % detect if ESC has been pressed to go back to get eyes
                    % screen
                    if strcmpi(oc, 'get_eyes')
                        teEcho('Exiting calibration, going back to get eyes screen.\n');
                        calibAccepted = false;
                        return
                    end
                        
                    
                    % calibration failed -- should we try again?
                    teEcho('%s\n', oc);
                    resp = input('Do you want to continue with an imperfect calibration (y) or retry (n)?', 's');
                    
                else
                    
                    % calibration succeeded -- accept it or try again?
                    teEcho('%s\n', oc); 
                    resp = input('Do you want to accept this calibration (y) or retry (n)?', 's');
                    
                end
                
                calibHappy = contains(lower(resp), 'y');
                
            end
            
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_full_calibration',...
                'data',         'calib_offset');       
            
            % hide calibration layer 
            obj.prLayers('et_calib_point').drawOnWindow = false;
            obj.prLayers('et_calib_point').drawOnPreview = false;
            obj.prLayers('et_calib').drawOnPreview = false;
            
            % restore BG/window limit colours
            obj.BackColour = old_bgCol;
            obj.WindowLimitBorderColour = old_wlCol;
            
        end
        
        function skipped = ETCalibrate_Initial(obj, pt)
        % performs an initial n-point calibration, which allows the eye
        % tracker to compute an initial calibration. The only way in which
        % this will fail is if the eye tracker itself decides that the data
        % is too poor. For that reason, this method will keep trying to
        % gather a valid (according to the eye tracker) calibration, unless
        % the experimenter chooses to give up. Note that
        % ETCalibrate_Improve should be calle after this method -- this
        % will judge the calibration on accuray/prec at each point and
        % attempt to improve noisy points. 
        
            skipped = false;
            if ~obj.EyeTracker.Valid
                error('Eye tracker not in valid state.')
            end    
            
            onset = teGetSecs;
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_initial_calibration',...
                'data',         'calib_onset');              
            
            msg{1} = '\tStage 1 (initial calibration):\n';
            msg{2} = '\tCollecting data for initial calibration. A calibration has not yet';
            msg{3} = '\tbeen computed.';
            teEcho('\n%s', msg{:});
            teEcho(' Press %s to accept this invalid calibration and move on. Press \n\t%s to go back to detecting eyes\n\n',...
                obj.KB_MOVEON, obj.KB_MOVEBACK);
            
            % set screen up for calibration
            obj.DrawCalibOnPreview = true;
            obj.BackColour = obj.ETCalibBackgroundColour;
            obj.RefreshDisplay;        
            obj.KeyFlush;
            
            % loop until valid calibration
            while ~pt.ETLastCalibrationSuccess &&...
                    ~obj.KeyPressed(obj.KB_MOVEON) &&...
                    ~obj.KeyPressed(obj.KB_MOVEBACK)
                
                % clear current calib and run calib schedule
                obj.EyeTracker.ClearCalibPoints;
                obj.DrawCalibrationResults;
                pt.RunSchedule;
                while pt.ScheduleRunning && ~obj.KeyPressed(obj.KB_MOVEON) &&...
                        ~obj.KeyPressed(obj.KB_MOVEBACK)
                    pt.Update
                    obj.DrawCalibPoint(pt)
                    obj.RefreshDisplay;
                end
                
                % determine calib success
                if pt.ETLastCalibrationSuccess
                    teEcho('\tSuccessfully computed a initial calibration.\n');
                else
                    teEcho('\tAttempt did not yield enough data for a valid calibration, retrying\n');
                end
                
            end
            
            % check for keyboard commands
            if obj.KeyPressed(obj.KB_MOVEON)
                skipped = true;
                return
            end
            if obj.KeyPressed(obj.KB_MOVEBACK)
                obj.KeyFlush
                obj.ETGetEyes;
            end

            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_initial_calibration',...
                'data',         'calib_offset');             
            
            % reset
            obj.DrawCalibOnPreview = false;
            obj.RefreshDisplay;
        
        end
        
        function skipped = ETCalibrate_Improve(obj, pt)
        % this must be run after ETCalibrate_Initial -- this collects data
        % and computes an initial calibration on the eye tracker. The
        % purpose of ETCalbrate_Improve is to recalibrate noisy points that
        % fail our data quality criteria (set by the 
        % ETCalibMinValidAccuracyDeg and ETCalibMinValidPrecisionDeg
        % properties). This method will keep trying until all points meet
        % both criteria, or the experimenter choooses to move on
        
            skipped = false;
            if ~obj.EyeTracker.Valid
                error('Eye tracker not in valid state.')
            end        
            
            onset = teGetSecs;
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_improve_calibration',...
                'data',         'calib_onset');              
            
            % set screen up for calibration
            obj.DrawCalibOnPreview = true;
            obj.BackColour = obj.ETCalibBackgroundColour;
            obj.RefreshDisplay;  
            
            % define calib schedule table
            cs = array2table([pt.Schedule(:, 1), pt.Schedule(:, 2),...
                false(size(pt.Schedule, 1), 1),...
                true(size(pt.Schedule, 1), 1)],...
                'VariableNames', {...
                'PointX',...
                'PointY',...
                'Valid',...
                'Measured',...
                });
            
            % sumamrise current calibration
            cs = obj.ETSummariseCalibration(...
                cs, pt.ETLastCalibrationOnset, pt.ETLastCalibrationOffset);
            obj.DrawCalibrationResults;
            obj.RefreshDisplay;   
                
            teEcho('\n\n\tStage 2 (improve noisy points):\n\n');
            
            % if all points are valid, we're done here
            if all(cs.Valid)
                teEcho('\tAll points on the initial calibration met criteria. Calibration complete.\n');
                teLine;
                return
            end
           
            % loop until all valid
            skipped = false;
            while ~all(cs.Valid) && ~skipped
                
                idx_invalid = ~cs.Valid;
                numInvalid = sum(~cs.Valid);
                teEcho('\t%d of %d points did not meet criteria. Recalibrating those points.\n',...
                    numInvalid, size(cs, 1));                
                
                % filter schedule for just the noisy points
%                 pt.Schedule = cs{idx_invalid, {'PointX', 'PointY'}};
                pt.Schedule = cs{:, {'PointX', 'PointY', 'Valid'}};

                pt.RunSchedule;
                while pt.ScheduleRunning && ~obj.KeyPressed(obj.KB_MOVEON) &&...
                        ~obj.KeyPressed(obj.KB_MOVEBACK)
                    pt.Update
                    obj.DrawCalibPoint(pt)
                    obj.RefreshDisplay;
                end
                
                % detect keypress to skip calib
                skipped = obj.KeyPressed(obj.KB_MOVEON) ||...
                    obj.KeyPressed(obj.KB_MOVEBACK);
                
                cs = obj.ETSummariseCalibration(cs,...
                    pt.ETLastCalibrationOnset, pt.ETLastCalibrationOffset);
                
%                 % determine calib success
%                 cs_tmp = array2table([pt.Schedule(:, 1), pt.Schedule(:, 2),...
%                     false(size(pt.Schedule, 1), 1),...
%                     true(size(pt.Schedule, 1), 1)],...
%                     'VariableNames', {...
%                     'PointX',...
%                     'PointY',...
%                     'Valid',...
%                     'Measured',...
%                     });
%                 cs(idx_invalid, :) = cs_tmp;
% 
%                 % sumamrise current calibration
%                 cs(idx_invalid, :) = obj.ETSummariseCalibration(...
%                     cs(idx_invalid, :), pt.ETLastCalibrationOnset, pt.ETLastCalibrationOffset);
                obj.DrawCalibrationResults;
                obj.RefreshDisplay;
                                
            end
      
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_improve_calibration',...
                'data',         'calib_offset'); 
            
            % reset
            obj.DrawCalibOnPreview = false;
            obj.RefreshDisplay;
        
        end
        
        function calibDef = ETSummariseCalibration(obj, calibDef, from, to)
        % take a calibration definition, calibDef, reads the calibration
        % summary from the eye tracker, reads gaze data between from and to
        % (the duration of the calib sequence) and computes summary
        % statistics for each calib point. Essentially, this is where we
        % convert the eye tracker's calibration summary to accuracy and
        % precision statistics
        
            numPoints = size(calibDef, 1);
            
            % if not calibrated, return
            if ~obj.EyeTracker.Calibrated
                return
            end
            
            % get data
            tab = obj.EyeTracker.Calibration.Table;
            
            % calculate median distance from screen during calibration
            gaze = arrayfun(@(from, to) obj.EyeTracker.GetGaze(from, to),...
                from, to, 'UniformOutput', false);
            dist = cellfun(@(x) x(:, [12, 27]), gaze, 'UniformOutput', false);
            medDist = nanmean(cellfun(@(x) nanmedian(x(:)) / 10, dist));
            
            % replace invalid values with nans
            val_l = tab.LeftValidity;
            val_r = tab.RightValidity;
            tab(~val_l, [3, 4, 9, 10, 13]) = array2table(nan(sum(~val_l), 5));
            tab(~val_r, [5, 6, 11, 12, 14]) = array2table(nan(sum(~val_r), 5));
            
        % convert offsets to degrees
        
            tab_deg = tab;    
            
            % convert cm to deg
            [tab_deg.LeftOffsetX, tab_deg.LeftOffsetY] = norm2deg(...
                tab_deg.LeftOffsetX, tab_deg.LeftOffsetY,...
                obj.DrawingSize(1), obj.DrawingSize(2), medDist);
            [tab_deg.RightOffsetX, tab_deg.RightOffsetY] = norm2deg(...
                tab_deg.RightOffsetX, tab_deg.RightOffsetY,...
                obj.DrawingSize(1), obj.DrawingSize(2), medDist);  
            
            % convert x, y offsets to euclidean offset distances
            tab_deg.LeftOffset = sqrt((tab_deg.LeftOffsetX .^ 2) +...
                (tab_deg.LeftOffsetY .^ 2));
            tab_deg.RightOffset = sqrt((tab_deg.RightOffsetX .^ 2) +...
                (tab_deg.RightOffsetY .^ 2));           
            
        % summaries are calculated for each calib point. Extract unique
        % calib points from the calib summary table
        
            % make keys for points
            pt_key = arrayfun(@(x, y) sprintf('%.1f_%.1f', x, y),...
                tab_deg.PointX, tab_deg.PointY, 'uniform', false);
            [pt_u, pt_i, pt_s] = unique(pt_key);
            smry = table;
            smry.Key = pt_u;
            smry.PointX = tab_deg.PointX(pt_i);
            smry.PointY = tab_deg.PointY(pt_i);
            
        % calculate summary statistics for each point
            
            % calculate number of gaze samples used for each point
            smry.NumSamples = accumarray(pt_s, ones(size(pt_s)), [], @sum);
            
            % calculate absolute accuracy for each point, separately on x,
            % y axes for each eye
            smry.LeftX  = accumarray(pt_s, tab.LeftX,   [], @nanmean);
            smry.LeftY  = accumarray(pt_s, tab.LeftY,   [], @nanmean);
            smry.RightX = accumarray(pt_s, tab.RightX,  [], @nanmean);
            smry.RightY = accumarray(pt_s, tab.RightY,  [], @nanmean);
            
            % calculate accuracy/precision - normalised coords, for x axis
            smry.LeftAccuracyX_norm =...
                accumarray(pt_s, tab.LeftOffsetX, [], @nanmean);
            smry.LeftPrecisionX_norm =...
                accumarray(pt_s, tab.LeftOffsetX, [], @nanrms);            
            smry.RightAccuracyX_norm =...
                accumarray(pt_s, tab.RightOffsetX, [], @nanmean);
            smry.RightPrecisionX_norm =...
                accumarray(pt_s, tab.RightOffsetX, [], @nanrms);             
            
            % calculate accuracy/precision - normalised coords, for y axis
            smry.LeftAccuracyY_norm =...
                accumarray(pt_s, tab.LeftOffsetY, [], @nanmean);
            smry.LeftPrecisionY_norm =...
                accumarray(pt_s, tab.LeftOffsetY, [], @nanrms);            
            smry.RightAccuracyY_norm =...
                accumarray(pt_s, tab.RightOffsetY, [], @nanmean);
            smry.RightPrecisionY_norm =...
                accumarray(pt_s, tab.RightOffsetY, [], @nanrms);                    
            
            % calculate accuracy/precision - normalised coords, averaged
            % across x and y
            smry.LeftAccuracy_norm =...
                accumarray(pt_s, tab.LeftOffset, [], @nanmean);
            smry.LeftPrecision_norm =...
                accumarray(pt_s, tab.LeftOffset, [], @nanrms);            
            smry.RightAccuracy_norm =...
                accumarray(pt_s, tab.RightOffset, [], @nanmean);
            smry.RightPrecision_norm =...
                accumarray(pt_s, tab.RightOffset, [], @nanrms);              
            
            % calculate accuracy/precision - degrees, averaged across x and
            % y
            smry.LeftAccuracy_deg =...
                accumarray(pt_s, tab_deg.LeftOffset, [], @nanmean);
            smry.LeftPrecision_deg =...
                accumarray(pt_s, tab_deg.LeftOffset, [], @nanrms);            
            smry.RightAccuracy_deg =...
                accumarray(pt_s, tab_deg.RightOffset, [], @nanmean);
            smry.RightPrecision_deg =...
                accumarray(pt_s, tab_deg.RightOffset, [], @nanrms);     
            
            % validity for each point
            minAcc = obj.ETCalibMinValidAccuracyDeg;
            minPrec = obj.ETCalibMinValidPrecisionDeg;
            pt_val_l =...
                smry.LeftAccuracy_deg <= minAcc &...
                smry.LeftPrecision_deg <= minPrec;
            pt_val_r = ...
                smry.RightAccuracy_deg <= minAcc &...
                smry.RightPrecision_deg <= minPrec;
            smry.Valid = pt_val_l | pt_val_r;
            
            % store in eye tracker
            obj.EyeTracker.Calibration.Summary = smry;
            
        % update calib def validity based on results
        
            for p = 1:numPoints
                
                % find point in summary
                xd = abs(smry.PointX - calibDef.PointX(p));
                yd = abs(smry.PointY - calibDef.PointY(p));
                nearest = find(xd < .001 & yd < .001);
                
                if isempty(nearest)
                    % no calib data for this point, mark as invalid
                    calibDef.Valid(p) = false;
                else
                    % mark validity based on summary validity
                    calibDef.Valid(p) = smry.Valid(nearest);
                end
                
            end
            
        end
        
        function ETMeasureDrift(obj, numPoints)
%             if ~obj.EyeTracker.Valid
%                 error('Eye tracker not valid.')
%             end
%             if ~obj.WindowOpen
%                 error('Window not open.')
%             end
            % default numner of points if missing
            if nargin == 1
                numPoints = 5;
            end
            
            % init vars
            vel = 3;
            sz = .5;
            col_dot = [0, 0, 0];
            col_bg = [255, 255, 255];
            obj.BackColour = col_bg;
            res = obj.Resolution;
            dur_norm = 4;
            
            % select points to measure
            drift = obj.prETDriftPoints;
            [~, so] = sort(drift(:, 3), 'descend');
            drift = drift(so, :);
            % do we have enough points to satisfy numPoints?
            if numPoints <= size(drift, 1)
                % yes - select top n points by priority
                sel = 1:numPoints;
            else
                % no - first select all points in priority order, then a
                % random selection to make up numbers
                sel = 1:size(drift, 1);
                % calculate how many more we need
                stillNeeded = numPoints - size(drift, 1);
                sel = [sel, randi(size(drift, 1), 1, stillNeeded)];
            end
            drift = drift(sel, :);
            % randomise order of points
            so = randperm(size(drift, 1));
            drift = drift(so, :);
            % get x, y coords
            pos_norm = drift(:, 1:2);
%             pos_px = obj.ScalePoint(pos_norm, 'rel2px');
            xg = pos_norm(:, 1);
            yg = pos_norm(:, 2);
            % calculate inter-point distances
            dists = sqrt((diff(pos_norm(:, 1)) .^ 2) +...
                (diff(pos_norm(:, 2)) .^ 2));
            % convert distances to durations
            durs = cumsum([0; dists * dur_norm]);
            % keyframes
            kf_x                = teKeyFrame;
            kf_x.TimeMode       = 'absolute';
            kf_x.Duration       = durs(end);
            kf_x.AddTimeValue   (durs, xg);
            kf_y                = teKeyFrame;
            kf_y.TimeMode       = 'absolute';
            kf_y.Duration       = durs(end);
            kf_y.AddTimeValue   (durs, yg);
            onset               = teGetSecs;
            kf_x.StartTime      = onset;
            kf_y.StartTime      = onset;
            % animate
            while ~kf_x.Finished
                % draw
                cx = kf_x.Value;
                cy = kf_y.Value;
                curPos = obj.ScalePoint([cx, cy], 'rel2px');
                Screen('DrawDots', obj.ptr, curPos, 16, col_dot, [], 2);
                obj.EyeTracker.MeasureDrift(cx, cy)
                obj.RefreshDisplay;                
            end
            % update priorities
            
            
            
%             % draw
%             for p = 2:numPoints
%                 % get start/end coords
%                 x1 = xg(p - 1);
%                 y1 = yg(p - 1);
%                 x2 = xg(p);
%                 y2 = yg(p);
%                 % keyframe
%                 kf = teKeyFrame;
%                 kf.AddTimeValue
%                 
%                 
%                 
%                 
%                 % init current x, y and vel
%                 cx = x1;
%                 cy = y1;
%                 xvel = vel * ((x2 - x1) / res(1));
%                 yvel = vel * ((y2 - y1) / res(2));
%                 % loop until at destination
%                 dist = sqrt(((cx - x2) .^ 2) + ((cy - y1) .^ 2));
%                 while dist > .2
%                     % update
%                     xvel = vel * ((x2 - x1) / res(1));
%                     yvel = vel * ((y2 - y1) / res(2));                    
%                     cx = cx + xvel;
%                     cy = cy + yvel;
%                     rect = teRectFromDims(cx, cy, sz, sz);
%                     dist = sqrt(((cx - x2) .^ 2) + ((cy - y1) .^ 2));
%                     % draw
%                     Screen('DrawDots', obj.ptr, [cx, cy], 16, col_dot, [], 2);
%                     obj.RefreshDisplay;
%                 end
%             end
        end
        
        function point = ETCreateCalibPoint(obj, x, y, size)
            point.x = x;
            point.y = y;
            point.size = size;
            point.rot = 0;
            point.rotChangePerS = 250;
            point.stim = obj.Stim.LookupRandom('key', 'et_calib_spiral*');
        end
        
        function point = ETRotateCalibPoint(obj, point, dur)
            % convert x, y to cm
            xy_cm = obj.ScalePoint([point.x, point.y], 'rel2cm');
            x = xy_cm(1); y = xy_cm(2);            
            % calculate rotation needed for this duration
            rotNeeded = point.rotChangePerS * dur;
            % keyframe
            kf = teKeyFrame;
            kf.Duration = dur;
            kf.AddTimeValue(0, point.rot);
            kf.AddTimeValue(1, point.rot + rotNeeded);
            % animate
            anim_onset = teGetSecs;
            kf.StartTime = anim_onset;
            while ~kf.Finished && ~obj.KeyPressed(obj.KB_MOVEBACK) &&...
                    ~obj.KeyPressed(obj.KB_MOVEON)
                % make rect
                sz = point.size;
                rect = [x - sz, y - sz, x + sz, y + sz];
                point.rot = kf.Value;
                % draw
                obj.DrawStim(point.stim, rect, point.rot)
                obj.RefreshDisplay;
            end          
        end
        
        function point = ETSizeCalibPoint(obj, point, toSize, dur)
            % convert x, y to cm
            xy_cm = obj.ScalePoint([point.x, point.y], 'rel2cm');
            x = xy_cm(1); y = xy_cm(2);     
            % size keyframes
            kf_size = teKeyFrame2;
            kf_size.TimeFormat = 'normalised';
            kf_size.Data = [...
                0.0,    point.size         ;...
                0.8,    toSize * 1.1       ;...
                1.0,    toSize             ];
            kf_size.Duration = dur;
            % calculate rotation needed for this duration
            rotNeeded = point.rotChangePerS * dur;
            % rotate keyframe
            kf_rot = teKeyFrame2;
            kf_rot.TimeFormat = 'normalised';
            kf_rot.Duration = dur;
            kf_rot.Data = [...
                0.0,    point.rot                   ;...
                1.0,    point.rot + rotNeeded       ];
            % animate
            anim_onset = teGetSecs;
            while teGetSecs - anim_onset < dur &&...
                    ~obj.KeyPressed(obj.KB_MOVEBACK) &&...
                    ~obj.KeyPressed(obj.KB_MOVEON)
                
                elap = (teGetSecs - anim_onset) / dur;
                % make rect
                sz = kf_size.GetValue(elap);
                rect = [x - sz, y - sz, x + sz, y + sz];
                point.rot = kf_rot.GetValue(elap);
                % draw
                obj.DrawStim(point.stim, rect, point.rot)
                obj.RefreshDisplay;
            end     
            % update point with current size
            point.size = toSize;
        end
        
        function point = ETMoveCalibPoint(obj, point, toX, toY)
            % defaults
            sz = point.size;
            vel = obj.ETCalibMoveVelocity;
            % convert x, y to cm
            fromX = point.x;
            fromY = point.y;
            xy_cm = obj.ScalePoint([fromX, fromY], 'rel2cm');
            fromX = xy_cm(1); fromY = xy_cm(2);
            xy_cm = obj.ScalePoint([toX, toY], 'rel2cm');
            toX_cm = xy_cm(1); toY_cm = xy_cm(2);            
            % calculate duration from distance and velocity
            dis = sqrt(((toX_cm - fromX) ^ 2) + ((toY_cm - fromY) ^ 2));
            dur = dis / vel;
            % keyframe x, y
            kf_x = teKeyFrame2;
            kf_x.Data = [0, fromX; 1, toX_cm];
            kf_x.TimeFormat = 'normalised';
            kf_x.Duration = dur;
            
            kf_y = teKeyFrame2;
            kf_y.Data = [0, fromY; 1, toY_cm];
            kf_y.TimeFormat = 'normalised';
            kf_y.Duration = dur;
            
            % calculate rotation needed for this duration
            rotNeeded = point.rotChangePerS * dur;            
            % rotate keyframe
            kf_rot = teKeyFrame2;
            kf_rot.TimeFormat = 'normalised';
            kf_rot.Data = [0, point.rot; 1, point.rot + rotNeeded];
            kf_rot.Duration = dur;
             
            % animate
            anim_onset = teGetSecs;
            while teGetSecs - anim_onset < dur &&...
                    ~obj.KeyPressed(obj.KB_MOVEBACK) &&...
                    ~obj.KeyPressed(obj.KB_MOVEON)
                % make rect
                elap = (teGetSecs - anim_onset) / dur;
                x = kf_x.GetValue(elap);
                y = kf_y.GetValue(elap);
                rect = [x - sz, y - sz, x + sz, y + sz];
                % draw
                obj.DrawStim(point.stim, rect, point.rot)
                obj.RefreshDisplay;
            end 
            point.x = toX;
            point.y = toY;
        end
        
        function DrawCalibrationResults(obj, pt)
            if ~obj.WindowOpen
                error('Window not open.')
            end
            % set up colours
            col_pt          = obj.COL_LABEL_FG;
            col_val_l       = [obj.COL_ET_LEFT, 255];
            col_val_r       = [obj.COL_ET_RIGHT, 255];
            col_inval_l     = [220, 000, 000, 128];
            col_inval_r     = [220, 000, 000, 128];
            sz_pt           = 30;
            sz_g            = 7;            

            % clear texture
            obj.ClearLayer('et_calib');
            Screen('TextSize', obj.prLayers('et_calib').ptr,...
                obj.prPreviewScaledFontSize);
            % draw semi-transparent background to darken existing stim
            Screen('FillRect', obj.prLayers('et_calib').ptr, [0, 0, 0, 200]); 
            
            % basic validity check
            if ~exist('pt', 'var') || isempty(pt)
                
                calib_val = false;
                
            else
            
                % convert point data to table
                tab = table;
                numPoints = size(pt.Schedule, 1);
                for p = 1:numPoints

                    % if not yet measured, skip
                    if ~pt.Schedule.measured(p), continue, end

                    % if not data (prob beacause calibration of this point
                    % failed)
                    if isnan(pt.Schedule.accuracy_l(p)) &&...
                            isnan(pt.Schedule.accuracy_r(p))
                        continue
                    end

                    gaze = pt.Schedule.gaze{p};
                    numGaze = size(gaze, 1);
                    tmp = table;

                    tmp.PointX = repmat(pt.Schedule.x(p), numGaze, 1);
                    tmp.PointY = repmat(pt.Schedule.y(p), numGaze, 1);
                    tmp.LeftX = gaze(:, 1);
                    tmp.LeftY = gaze(:, 2);
                    tmp.RightX = gaze(:, 3);
                    tmp.RightY = gaze(:, 4);
                    tmp.LeftValidity = repmat(pt.Schedule.valid(p), numGaze, 1);
                    tmp.RightValidity = repmat(pt.Schedule.valid(p), numGaze, 1);
                    tmp.LeftOffsetX = pt.Schedule.offset_l_x{p};
                    tmp.LeftOffsetY = pt.Schedule.offset_l_y{p};
                    tmp.RightOffsetX = pt.Schedule.offset_r_x{p};
                    tmp.RightOffsetY = pt.Schedule.offset_r_y{p};
                    tmp.LeftOffset = pt.Schedule.offset_l{p};
                    tmp.RightOffset = pt.Schedule.offset_l{p};

                    tab = [tab; tmp];

                end
    
                calib_val = ~isempty(tab);
                
            end
            
            if ~calib_val
                if ~obj.DisableTextDrawing
                    DrawFormattedText(obj.prLayers('et_calib').ptr,...
                        'No valid calibration', 'center', 'center', col_pt);
                end
                return
            end
            
            numGaze = size(tab, 1);

            % calib points
            w = obj.prLayers('et_calib').w;
            h = obj.prLayers('et_calib').h;
            pt_x_all = tab.PointX .* w;
            pt_y_all = tab.PointY .* h;
            pt_x = pt.Schedule.x * w;
            pt_y = pt.Schedule.y * h;

            % convert x, y to rect for drawing by PTB
            pt_rect = zeros(4, numPoints);
            for p = 1:numPoints
                pt_rect(:, p) =...
                    teRectFromDims(pt_x(p), pt_y(p), sz_pt, sz_pt)';
            end                
            % draw points
            Screen('FillOval', obj.prLayers('et_calib').ptr, col_pt, pt_rect, 3);

            % gaze points
            g_l = [tab.LeftX * w, tab.LeftY * h]';
            g_r = [tab.RightX * w, tab.RightY * h]';
            % colours - left 
            val_l = tab.LeftValidity;
            numLeftInval = sum(~val_l);
            g_col_l = repmat(col_val_l', 1, numGaze);
            g_col_l(:, ~val_l) = repmat(col_inval_l', 1, numLeftInval);
            % colours - right
            val_r = tab.RightValidity;
            numRightInval = sum(~val_r);
            g_col_r = repmat(col_val_r', 1, numGaze);
            g_col_r(:, ~val_r) = repmat(col_inval_r', 1, numRightInval);
            % combine points and colours for drawing
            g = [g_l, g_r];
            g_col = [g_col_l, g_col_r];
            % draw gaze 
            Screen('DrawDots', obj.prLayers('et_calib').ptr, g, sz_g, g_col,...
                [], 2);

            % coords for lines connecting points to gaze samples
            quiv_x = reshape([pt_x_all', pt_x_all'; g(1, :)], 1, []);
            quiv_y = reshape([pt_y_all', pt_y_all'; g(2, :)], 1, []);
            quiv_coords = [quiv_x; quiv_y];
            % draw quiver
            g_col(4, :) = 30;
            Screen('DrawLines', obj.prLayers('et_calib').ptr, quiv_coords,...
                2, [g_col, g_col]);

            % draw accuracy and precision
            alx = pt.Schedule.centroid_l_x;
            aly = pt.Schedule.centroid_l_y;
            arx = pt.Schedule.centroid_r_x;
            ary = pt.Schedule.centroid_r_y;
            prec_lxn = pt.Schedule.precision_l;
            prec_lyn = pt.Schedule.precision_l;
            prec_rxn = pt.Schedule.precision_r;
            prec_ryn = pt.Schedule.precision_r;            

            % rescale to pixels
            apos_l  = [alx * w, aly * h];
            apos_r  = [arx * w, ary * h];
            aw_l    = [prec_lxn * w, prec_lyn * h];
            aw_r    = [prec_rxn * w, prec_ryn * h];

            % make rects
            arect_l = arrayfun(@(x, y, w, h) teRectFromDims(...
                x, y, w, h), apos_l(:, 1), apos_l(:, 2), aw_l(:, 1), aw_l(:, 2),...
                'uniform', false);
            arect_r = arrayfun(@(x, y, w, h) teRectFromDims(...
                x, y, w, h), apos_r(:, 1), apos_r(:, 2), aw_r(:, 1), aw_r(:, 2),...
                'uniform', false);  

            % draw left and right accuracy
            Screen('FrameOval', obj.prLayers('et_calib').ptr, col_val_l,...
                vertcat(arect_l{:})', 3);
            Screen('FrameOval', obj.prLayers('et_calib').ptr, col_val_r,...
                vertcat(arect_r{:})', 3);     

            % print accuracy and precision
            val     = pt.Schedule.valid;
            % get vars
            acc_l   = pt.Schedule.accuracy_deg_l;
            prec_l   = pt.Schedule.precision_deg_l;
            acc_r   = pt.Schedule.accuracy_deg_r;
            prec_r   = pt.Schedule.precision_deg_r;            
            % compute text position
            x       = pt.Schedule.x;
            y       = pt.Schedule.y;
            tx      = x * w;
            ty      = (y + .05) * h;
            tw      = .2 * w;
            th      = .2 * h;
            tpos = [tx, ty];
            trect   = arrayfun(@(x, y) teRectFromDims(x, y, tw, th),...
                tpos(:, 1), tpos(:, 2), 'uniform', false);
            halign  = repmat({'left'}, length(x), 1);
            halign(x > .51) = repmat({'right'}, sum(x > .51), 1);
            halign(x == .5) = repmat({'center'}, sum(x == .5), 1);
            % colour by validity
            tcol    = repmat({col_pt}, numel(val), 1);
            tcol(~val) = repmat({[220, 000, 000]}, sum(~val), 1);
            % make string
            tdeg = ' deg';
            tstr = cell(numPoints, 1);
            for p = 1:numPoints
                
                if ~pt.Schedule.measured(p) || (isnan(acc_l(p)) && isnan(acc_r(p)))
                    tstr{p} = 'Measuring...';
                else
                    tstr{p} = sprintf('Left: %.2f%s (%.2f%s)\nRight: %.2f%s (%.2f%s)',...
                        acc_l(p), tdeg, prec_l(p), tdeg, acc_r(p),...
                        tdeg, prec_r(p), tdeg);
                end
                
            end
                
%             tstr    = arrayfun(@(acc_l, prec_l, acc_r, prec_r)...
%                 sprintf('Left: %.2f%s (%.2f%s)\nRight: %.2f%s (%.2f%s)',...
%                 acc_l, tdeg, prec_l, tdeg, acc_r, tdeg, prec_r, tdeg),...
%                 acc_l, prec_l, acc_r, prec_r, 'uniform', false);
            % draw shadow
            cellfun(@(str, rect, halign) DrawFormattedText(obj.prLayers('et_calib').ptr,...
                str, halign, 'center', [000, 000, 000], [], [], [], [], [],...
                rect + 1), tstr, trect, halign);                
            % draw text
            cellfun(@(str, rect, col, halign) DrawFormattedText(obj.prLayers('et_calib').ptr,...
                str, halign, 'center', col, [], [], [], [], [],...
                rect), tstr, trect, tcol, halign);           

        end
        
        function DrawCalibrationResults_old(obj, pt)
            if ~obj.WindowOpen
                error('Window not open.')
            end
            % set up colours
            col_pt          = obj.COL_LABEL_FG;
            col_val_l       = [obj.COL_ET_LEFT, 255];
            col_val_r       = [obj.COL_ET_RIGHT, 255];
            col_inval_l     = [220, 000, 000, 128];
            col_inval_r     = [220, 000, 000, 128];
            sz_pt           = 30;
            sz_g            = 7;            

            % clear texture
            obj.ClearLayer('et_calib');
            Screen('TextSize', obj.prLayers('et_calib').ptr,...
                obj.prPreviewScaledFontSize);
            % draw semi-transparent background to darken existing stim
            Screen('FillRect', obj.prLayers('et_calib').ptr, [0, 0, 0, 200]);            
                
            if obj.EyeTracker.Calibrated 
                % get calibration results table
                tab = obj.EyeTracker.Calibration.Table;
                numGaze = size(tab, 1);
                
                % calib points
                w = obj.prLayers('et_calib').w;
                h = obj.prLayers('et_calib').h;
                pt_x_all = tab.PointX .* w;
                pt_y_all = tab.PointY .* h;
                pt_x = obj.EyeTracker.Calibration.Points(:, 1) .* w;
                pt_y = obj.EyeTracker.Calibration.Points(:, 2) .* h;
                % convert x, y to rect for drawing by PTB
                numPoints = length(pt_x);
                pt_rect = zeros(4, numPoints);
                for pt = 1:numPoints
                    pt_rect(:, pt) =...
                        teRectFromDims(pt_x(pt), pt_y(pt), sz_pt, sz_pt)';
                end                
                % draw points
                Screen('FillOval', obj.prLayers('et_calib').ptr, col_pt, pt_rect, 3);
                
                % gaze points
                g_l = [tab.LeftX * w, tab.LeftY * h]';
                g_r = [tab.RightX * w, tab.RightY * h]';
                % colours - left 
                val_l = tab.LeftValidity;
                numLeftInval = sum(~val_l);
                g_col_l = repmat(col_val_l', 1, numGaze);
                g_col_l(:, ~val_l) = repmat(col_inval_l', 1, numLeftInval);
                % colours - right
                val_r = tab.RightValidity;
                numRightInval = sum(~val_r);
                g_col_r = repmat(col_val_r', 1, numGaze);
                g_col_r(:, ~val_r) = repmat(col_inval_r', 1, numRightInval);
                % combine points and colours for drawing
                g = [g_l, g_r];
                g_col = [g_col_l, g_col_r];
                % draw gaze 
                Screen('DrawDots', obj.prLayers('et_calib').ptr, g, sz_g, g_col,...
                    [], 2);
                
                % coords for lines connecting points to gaze samples
                quiv_x = reshape([pt_x_all', pt_x_all'; g(1, :)], 1, []);
                quiv_y = reshape([pt_y_all', pt_y_all'; g(2, :)], 1, []);
                quiv_coords = [quiv_x; quiv_y];
                % draw quiver
                g_col(4, :) = 30;
                Screen('DrawLines', obj.prLayers('et_calib').ptr, quiv_coords,...
                    2, [g_col, g_col]);
                
                % draw accuracy and precision
                alx     = obj.EyeTracker.Calibration.Summary.LeftX;                 % accuracy left x
                aly     = obj.EyeTracker.Calibration.Summary.LeftY;                 % accuracy lefy y
                arx     = obj.EyeTracker.Calibration.Summary.RightX;                % accuracy right x
                ary     = obj.EyeTracker.Calibration.Summary.RightY;                % accuracy right y
                prec_ln = obj.EyeTracker.Calibration.Summary.LeftPrecision_norm;    % precision left
                prec_rn = obj.EyeTracker.Calibration.Summary.RightPrecision_norm;   % precision right
                prec_lxn= obj.EyeTracker.Calibration.Summary.LeftPrecisionX_norm;   % precision left x
                prec_lyn= obj.EyeTracker.Calibration.Summary.LeftPrecisionY_norm;   % precision left y
                prec_rxn= obj.EyeTracker.Calibration.Summary.RightPrecisionX_norm;  % precision right x                 
                prec_ryn= obj.EyeTracker.Calibration.Summary.RightPrecisionY_norm;  % precision right y                 
                
                % rescale to pixels
                apos_l  = [alx * w, aly * h];
                apos_r  = [arx * w, ary * h];
                aw_l    = [prec_lxn * w, prec_lyn * h];
                aw_r    = [prec_rxn * w, prec_ryn * h];
                
                % make rects
                arect_l = arrayfun(@(x, y, w, h) teRectFromDims(...
                    x, y, w, h), apos_l(:, 1), apos_l(:, 2), aw_l(:, 1), aw_l(:, 2),...
                    'uniform', false);
                arect_r = arrayfun(@(x, y, w, h) teRectFromDims(...
                    x, y, w, h), apos_r(:, 1), apos_r(:, 2), aw_r(:, 1), aw_r(:, 2),...
                    'uniform', false);  
                
                % draw left and right accuracy
                Screen('FrameOval', obj.prLayers('et_calib').ptr, col_val_l,...
                    vertcat(arect_l{:})', 3);
                Screen('FrameOval', obj.prLayers('et_calib').ptr, col_val_r,...
                    vertcat(arect_r{:})', 3);     
                
                % print accuracy and precision
                val     = obj.EyeTracker.Calibration.Summary.Valid;
                % get vars
                acc_l   = obj.EyeTracker.Calibration.Summary.LeftAccuracy_deg;
                prec_l  = obj.EyeTracker.Calibration.Summary.LeftPrecision_deg;
                acc_r   = obj.EyeTracker.Calibration.Summary.RightAccuracy_deg;
                prec_r  = obj.EyeTracker.Calibration.Summary.RightPrecision_deg;
                % compute text position
                x       = obj.EyeTracker.Calibration.Summary.PointX;
                y       = obj.EyeTracker.Calibration.Summary.PointY;
                tx      = x * w;
                ty      = (y + .05) * h;
                tw      = .2 * w;
                th      = .2 * h;
                tpos = [tx, ty];
                trect   = arrayfun(@(x, y) teRectFromDims(x, y, tw, th),...
                    tpos(:, 1), tpos(:, 2), 'uniform', false);
                halign  = repmat({'left'}, length(x), 1);
                halign(x > .51) = repmat({'right'}, sum(x > .51), 1);
                halign(x == .5) = repmat({'center'}, sum(x == .5), 1);
                % colour by validity
                tcol    = repmat({col_pt}, numel(val), 1);
                tcol(~val) = repmat({[220, 000, 000]}, sum(~val), 1);
                % make string
                tdeg = ' deg';
                tstr    = arrayfun(@(acc_l, prec_l, acc_r, prec_r)...
                    sprintf('Left: %.2f%s (%.2f%s)\nRight: %.2f%s (%.2f%s)',...
                    acc_l, tdeg, prec_l, tdeg, acc_r, tdeg, prec_r, tdeg),...
                    acc_l, prec_l, acc_r, prec_r, 'uniform', false);
                % draw shadow
                cellfun(@(str, rect, halign) DrawFormattedText(obj.prLayers('et_calib').ptr,...
                    str, halign, 'center', [000, 000, 000], [], [], [], [], [],...
                    rect + 1), tstr, trect, halign);                
                % draw text
                cellfun(@(str, rect, col, halign) DrawFormattedText(obj.prLayers('et_calib').ptr,...
                    str, halign, 'center', col, [], [], [], [], [],...
                    rect), tstr, trect, tcol, halign);           
            else
                    DrawFormattedText(obj.prLayers('et_calib').ptr,...
                        'No valid calibration', 'center', 'center', col_pt);
            end
        end
        
        function DrawCalibrationPoints(obj)
            if isempty(obj.ETCalibPoint)
                return
            end
        end
        
        function ResetCalibPoint(obj)
            obj.ETCalibPoint = teCalibrationPoint_posthoc(obj);
        end
        
        function calibAccepted = ETCalibrateOld(obj)
            if ~obj.EyeTracker.Valid
                error('Eye tracker not in valid state.')
            end
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_calibration',...
                'data',         'calib_onset');               
            % enter calibration mode
            obj.EyeTracker.BeginCalibration;
            obj.DrawCalibOnPreview = true;
            obj.BackColour = obj.ETCalibBackgroundColour;
            obj.RefreshDisplay;
            calibOnset = teGetSecs;
            % if calib status is empty (no calib run yet), fill it from
            % calib def (which details the coords of each point) and with
            % empty validity information
            if isempty(obj.prETCalibStatus)
                calibDef = obj.prETCalibDef;
                valid = false(size(calibDef, 1), 1);
                measured = false(size(calibDef, 1), 1);
                obj.prETCalibStatus = array2table([...
                        calibDef,...
                        valid,...
                        measured],...
                    'variablenames', {...
                        'PointX',...
                        'PointY',...
                        'Valid',...
                        'Measured'});
            end
            % get calib status
            cs = obj.prETCalibStatus;
            numPoints = size(cs, 1);
            % reset measured flags
            cs.Measured = false(numPoints, 1);
            % loop until all valid, or key pressed to move on/back
            obj.KeyFlush;
            moveOn = false;
            moveBack = false;
            finished = false;
            firstPoint = true;
            calibAccepted = false;
            obj.prCalibDebug = [];
            while ~finished && ~moveOn && ~moveBack
                
                % if all points are valid, query whether to wipe calib and 
                % start again, or to accept
                if all(cs.Valid)
                    % get image for participant to look at
                    img = obj.Stim.LookupRandom('Keys', 'et_image');
                    obj.DrawStim(img);
                    obj.RefreshDisplay;
                    teEcho('All calibration points are valid. Do you want to accept this calibration (y) or discard it and start again (n)? >');
                    ListenChar
                    resp = input('', 's');
                    if obj.DisableKeyboardDuringSession && obj.prSessionStarted
                        ListenChar(2);
                    end
                    if ~isempty(resp) && ischar(resp) &&...
                            instr(lower(resp), 'n')
                        % wipe and start again
                        cs.Valid = false(numPoints, 1);
                        cs.Measured = false(numPoints, 1);
                        obj.EyeTracker.ClearCalibPoints
                    else
                        calibAccepted = true;
                        break
                    end
                end
                
                % find a point to calibrate, get x, y, coords
                needCalib = find(~cs.Valid & ~cs.Measured);
                numNeeded = length(needCalib);
                currentPointIdx = needCalib(randi(numNeeded));
                x = cs.PointX(currentPointIdx);
                y = cs.PointY(currentPointIdx);
                % prepare point for calibration
                if firstPoint
                    % this is the first point, create a calib point
                    % structure and initialise it with the first x, y coord
                    cpoint = obj.ETCreateCalibPoint(x, y,...
                        obj.ETCalibStartSize);
                    firstPoint = false;
                else
                    % this is not the first point. Move the existing calib
                    % point structure to the location of the current point
                    cpoint = obj.ETMoveCalibPoint(cpoint, x, y);
                    % look up a random sound and play it
                    snd = obj.Stim.LookupRandom('Key', 'fix_snd*');
                    snd.CurrentTime = 0;
                    obj.PlayStim(snd);                    
                    % grow to full size
                    cpoint = obj.ETSizeCalibPoint(cpoint,...
                        obj.ETCalibStartSize, .35);                
                end
                % rotate and shrink
                cpoint = obj.ETRotateCalibPoint(cpoint, obj.ETCalibDurWait);
                cpoint = obj.ETSizeCalibPoint(cpoint, obj.ETCalibEndSize,...
                    obj.ETCalibDurShrink);
                % measure
                obj.EyeTracker.CalibratePoint(x, y)    
                cs.Measured(currentPointIdx) = true;
                
                % try to catch errors where the point has gone offscreen
                if cpoint.x > 1 || cpoint.x < 0 ||...
                        cpoint.y > 1 || cpoint.y < 0
                    warning('Calib point off screen!')
                end
                
                % check keyboard
                moveOn = obj.KeyPressed(obj.KB_MOVEON);
                moveBack = obj.KeyPressed(obj.KB_MOVEBACK);
                
%                 fprintf('%.2f %.2f\n', cpoint.x, cpoint.y);
                
                % if all points are measured, compute calibration
                if all(cs.Measured) || moveOn
                    % compute calibration and summarise
                    obj.EyeTracker.ComputeCalibration;
                    cs = obj.ETSummariseCalibration(cs, calibOnset, teGetSecs);
                    obj.DrawCalibrationResults
                    obj.RefreshDisplay('noKeyUpdate');
                    % set any non-valid to be measured again
                    notVal = ~cs.Valid;
                    numNotVal = sum(notVal);
                    cs.Measured(notVal) = false(numNotVal, 1);
                    if any(notVal)
                        teEcho('Some points not valid, retrying - press %s to move on, or %s to move back.\n',...
                            obj.KB_MOVEON, obj.KB_MOVEBACK);
                    end
                end

            end
            % update status 
            obj.prETCalibStatus = cs;
%             % update tracker
%             obj.Tracker.EyeTrackerCalibration = obj.EyeTracker.Calibration;
            % exit calibration mode
            obj.EyeTracker.EndCalibration
            obj.DrawCalibOnPreview = false;
            % flush buffer to save everything to disk
            obj.FlushBuffer
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'et_calibration',...
                'data',         'geteyes_offset');               
        end
        
        function ETPosthocCalibration(obj)
            
            teEcho('Performing post-hoc calibration...\n');
            
            % make calibration layer visible
            obj.prLayers('et_calib_point').drawOnWindow = true;
            obj.prLayers('et_calib_point').drawOnPreview = true;            
            
            old_bgCol = obj.BackColour;
            old_wlCol = obj.WindowLimitBorderColour;
            obj.BackColour = obj.ETCalibBackgroundColour;
            obj.WindowLimitBorderColour = obj.ETCalibBackgroundColour;
            
            obj.ETCalibPoint.RunSchedule;
            while obj.ETCalibPoint.ScheduleRunning 
                obj.DrawCalibPoint
                obj.RefreshDisplay;
            end
            obj.prETPHCLastOffset = teGetSecs;
            obj.ETPosthocCalibrationResults = obj.ETCalibPoint;
            
            obj.BackColour = old_bgCol;
            obj.WindowLimitBorderColour= old_wlCol;
            
            % hide calibration layer 
            obj.prLayers('et_calib_point').drawOnWindow = false;
            obj.prLayers('et_calib_point').drawOnPreview = false;
            
        end
        
        % keyboards
        function InitialiseKeyboards(obj)
            obj.StopKeyboardReplay()
            % clear collection
            obj.Keyboards = teCollection('struct');
            obj.prKeyboardAssignment = teCollection('double');
            obj.prActiveKeyboard = [];
            % get all keyboard data
            [kIdx, kName, kInfo] = GetKeyboardIndices;
            if isempty(kIdx)
                error('No keyboards found.')
            end
            % loop through and store
            for k = 1:length(kIdx)
                % if keyboard name is blank, use a generic name. It seems
                % that PTB sometimes doesn't return a name
                if isempty(kName{k})
                    kName{k} = sprintf('Keyboard_%02d', k);
                end
                % if no keyboard name, exclude it
                if ~isempty(kName{k})
                    kInfo{k}.idx = kIdx(k);
                    obj.Keyboards(kName{k}) = kInfo{k};
                    obj.AddLog(...
                        'source',   'presenter',...
                        'topic',    'keyboard_discovered',...
                        'kb_idx',   kIdx,...
                        'kb_name',  kName{k});
                end
            end
            teEcho('Found %d keyboards.\n', obj.Keyboards.Count);
            % assign the first keyboard that was found to be the default,
            % operator, and participant keyboard. This is a good default
            % for getting things up and running, regardless of the number
            % of attached keyboards. 
            obj.AssignKeyboard('default', obj.Keyboards.Keys{1});
            obj.AssignKeyboard('operator', obj.Keyboards.Keys{1});
            obj.AssignKeyboard('participant', obj.Keyboards.Keys{1});
            obj.SwitchKeyboard('default');
        end
        
        function AssignKeyboard(obj, assignedName, keyboardName)
            % if no keyboards known, try initialising, otherwise throw an
            % error
            if obj.Keyboards.Count == 0
                obj.InitialiseKeyboards
                if obj.Keyboards.Count == 0
                    error('No keyboards found.')
                end
            end
            if exist('keyboardName', 'var') && ~isempty(keyboardName)
                % if a keyboard name was supplied, look this up 
                kb = obj.Keyboards(keyboardName);
                if isempty(kb)
                    % specified keyboard name not found. If there is
                    % exactly one keyboard that has been found, then warn
                    % and default to that keyboard. Otherwise, throw an
                    % error. 
                    if obj.Keyboards.Count == 1
                        obj.AssignKeyboard(assignedName, obj.Keyboards.Keys{1})
                        warning('No keyboard with name ''%s'' was found, default keyboard %s used instead.',...
                            keyboardName, obj.Keyboards.Keys{1})
                        return
                    else
                        error('No keyboard with name ''%s'' was found.', keyboardName)
                    end
                else
                    % get keyboard device idx
                    dev = kb.idx;
                end
            else
                % no keyboard name was supplied, so the user must press a
                % key to identify a keyboard to assign
                teEcho('Found %d keyboards.\n\nRepeatedly press the Tab key on the keyboard you wish to designate as\nthe %s keyboard\n\n',...
                    obj.Keyboards.Count, assignedName);
                % repeatedly loop through keyboards until a keypress is
                % detected
                resumeInput = onCleanup(@() ListenChar(0));
                ListenChar(2)
                pressed = false;
                while ~pressed
                    for k = 1:obj.Keyboards.Count
                        % create a queue for the current keyboard
                        dev = obj.Keyboards(k).idx;
                        obj.createKeyboardQueue(dev)
                        KbQueueStart(dev);
                        WaitSecs(0.1);
                        pressed = KbQueueCheck(dev);
                        KbQueueStop(dev)
                        if pressed, break, end
                    end
                end
                clear resumeInput
                keyboardName = obj.Keyboards.Keys{k};
            end
            % store assignment
            obj.prKeyboardAssignment(assignedName) = dev;
            % if only one keyboard, switch to it
            if obj.prKeyboardAssignment.Count == 1
                obj.SwitchKeyboard(assignedName)
            end
            % reports
            teEcho('Assigned the keyboard named ''%s'' to be the ''%s'' keyboard.\n',...
                keyboardName, assignedName);
        end
        
        function SwitchKeyboard(obj, assignedName)
            % search for an assigned keyboard 
            dev = obj.prKeyboardAssignment(assignedName);
            if isempty(dev)
                error('No keyboard with assigned name %s found.',...
                    assignedName)
            else
                % start listening
                obj.createKeyboardQueue(dev)
                KbQueueStart(dev);
                obj.prActiveKeyboard = dev;
                obj.prKeyboardRole = assignedName;
                obj.prKB_empty = true;
                if ~isempty(obj.prKeyboardReplay)
                    obj.prKeyboardReplay.Flush(GetSecs);
                end
                teEcho('Switched to the %s keyboard\n', assignedName);
                obj.AddLog(...
                    'source',           'presenter',...
                    'topic',            'keyboard_change',...
                    'activekb_idx',     obj.prActiveKeyboard,...
                    'activekb_name',    assignedName);
            end 
        end
        
        function startTime = StartKeyboardReplay(obj, events, startTime)
        % Replace response input with a timed script until StopKeyboardReplay.
        % Each row gives seconds since startTime (GetSecs), role, key and down.
        % The physical quit key remains available throughout a test.

            if nargin < 3
                startTime = [];
            end
            if ~isempty(obj.prKeyboardReplay)
                error('tePresenter:ReplayRunning', 'Stop the current keyboard replay first.')
            end
            replay = teKeyboardReplay(events, startTime);
            if ~all(ismember(string(events.role), string(obj.prKeyboardAssignment.Keys)))
                error('tePresenter:UnknownRole', 'Assign each keyboard role before replay.')
            end

            % Keep the operator queue live if the task uses another keyboard.
            operator = obj.prKeyboardAssignment('operator');
            if operator ~= obj.prActiveKeyboard
                obj.createKeyboardQueue(operator)
                KbQueueStart(operator)
            end
            obj.KeyFlush
            obj.prReplayQuitLevel = 0;
            obj.prKeyboardReplay = replay;
            startTime = replay.StartTime;
            obj.AddLog('source', 'presenter', 'topic', 'keyboard_replay', ...
                'data', 'synthetic_onset', 'getsecstime', startTime, ...
                'eventcount', height(events))
        end

        function StopKeyboardReplay(obj)
        % Discard pending input before returning control to the real keyboard.

            if isempty(obj.prKeyboardReplay)
                return
            end
            obj.KeyFlush
            obj.prKeyboardReplay = [];
            obj.AddLog('source', 'presenter', 'topic', 'keyboard_replay', ...
                'data', 'synthetic_offset')
        end

        function KeyFlush(obj)
        % Clear both the last result and queued transitions up to this call.

            if isempty(obj.prActiveKeyboard)
                error('No active keyboard has been set.')
            end
            KbQueueFlush(obj.prActiveKeyboard);
            if ~isempty(obj.prKeyboardReplay)
                operator = obj.prKeyboardAssignment('operator');
                if operator ~= obj.prActiveKeyboard
                    KbQueueFlush(operator);
                end
                obj.prKeyboardReplay.Flush(GetSecs);
            end
            obj.prKB_empty = true;
        end

        function KeyUpdate(obj)
        % Read once per update. Tasks can query the result more than once.

            if isempty(obj.prActiveKeyboard)
                return
            end
            [obj.prKB_lastPress, obj.prKB_lastRelease, realQuit] = obj.readKeyboard();
            obj.prKB_empty = false;

            if obj.FullDebugOutput && any(obj.prKB_lastPress)
                disp(KbName(obj.prKB_lastPress))
            end
            if obj.prSessionStarted
                obj.processKeyboardCommands(realQuit)
            end
        end

        function down = KeyHeld(obj, keyName, sampleTimes)
        % Read one key without consuming pending presses or releases.
        % Optional sample times use GetSecs. Live input repeats the current
        % state because PTB cannot reconstruct a past hold from KbCheck.

            if nargin < 3
                sampleTimes = GetSecs;
            end
            code = KbName(char(keyName));
            if ~isscalar(code)
                error('tePresenter:KeyHeld', 'Supply a single unambiguous key name.')
            end
            if isempty(obj.prKeyboardReplay)
                [~, ~, keys] = KbCheck(obj.prActiveKeyboard);
                down = repmat(keys(code) ~= 0, size(sampleTimes));
            else
                down = obj.prKeyboardReplay.Held(obj.prKeyboardRole, code, sampleTimes);
            end
        end

        function [pressed, when, duration] = KeyPressed(obj, keyName)
            if nargin == 1
                keyName = [];
            end
            [pressed, when, duration] =...
                obj.KeyQuery(keyName, 'prKB_lastPress');
        end
        
        function [released, when, duration] = KeyReleased(obj, keyName)
            if nargin == 1
                keyName = [];
            end            
            [released, when, duration] =...
                obj.KeyQuery(keyName, 'prKB_lastRelease');
        end
        
        function [pressed, when, duration] = KeyQuery(obj, keyName, event)
        % Return PTB event time and elapsed seconds since that event.
        % Release-only polls are valid even if no key went down in this poll.

            if isempty(obj.prActiveKeyboard)
                error('No active keyboard has been set.')
            end
            pressed = false;
            when = [];
            duration = [];
            if obj.prKB_empty
                return
            end

            times = obj.(event);
            if ~any(times)
                return
            end
            if isempty(keyName)
                % Retain the earliest of the per-key last times for any key.
                when = min(times(times > 0));
            else
                when = times(KbName(keyName));
            end
            pressed = when ~= 0;
            if nargout > 2 && any(pressed)
                duration = GetSecs - when;
                duration(~pressed) = nan;
            end
        end

        % lists
        function [comp, map, taskKey, trialCounter] =...
                CompileList(obj, val, level, trialCounter, numSamples,...
                startSample)
            % convert a list to a compiled list of task instructions, and
            % an overview hierarchical map. This method can recurse, so the
            % outputs are optionally passed as inputs. 
            
            % check/retrieve list
            list = obj.AssertList(val);
            
            if obj.FullDebugOutput
                teEcho('Compiling list %s\n', list.Name);
            end             
            
            % if not passed, init output vars
            comp = {};
            map = {};
            taskKey = {};
            if ~exist('level', 'var') || isempty(level)
                level = 1;
            end
            if ~exist('trialCounter', 'var') || isempty(trialCounter)
                trialCounter = 0;
            end
            
            % if numSamples is specified, then we just want that number
            % from the list. This allows nested lists to be called with a
            % specific number of samples. If numSampes is not specified
            % then use the .Numsamples properly of the target list. 
            if ~exist('numSamples', 'var') || isempty(numSamples)
                numSamples = list.NumSamples;
            end
            if ~isnumeric(numSamples) || ~isscalar(numSamples) ||...
                    numSamples < 1
                error('numSamples must be a positive numeric scalar.')
            end
            
            if ~exist('startSample', 'var') || isempty(startSample)
                startSample = list.StartSample;
            end
            if ~isnumeric(startSample) || ~isscalar(startSample) ||...
                    startSample < 1
                error('startSample must be a positive numeric scalar.')
            end
            
            % calculate list sampling - needed in case a block list is
            % called multple times, in which case we want the randomisation
            % to be different each time it is called. This is set in each
            % list, so block lists that expect to be called more than once
            % will have the RecalculateEachTime property set to true.
            % Otherwise we don't recalculate, beacuse the order should
            % remain stable across a session. 
            if list.RecalculateSamplingEachTime
                if obj.FullDebugOutput
                    teEcho('(Re)calculating sampling for list %s\n',...
                        list.Name);
                end
                list.CalculateSampling;
            end
            
            % based upon startSample and numSamples, calculate the list
            % items to compile
            s1 = startSample;
            s2 = startSample + numSamples - 1;
            if s1 > list.NumSamples
                error('Start sample of %d is beyond the size of the list (%d)',...
                    s1, list.NumSamples)
            elseif s2 > list.NumSamples
                warning('End sample of %d is beyond the size of the list (%d), update list NumSamples to %d',...
                    s2, list.NumSamples, s2)                
                list.NumSamples = numSamples;
            elseif s1 < 1
                error('Start sample must be >= 1.')
            elseif s2 < 1
                error('End sample must be >= 1.')
            end
                
            % loop through
            samples = list.SampleTable;
            for l = s1:s2
                % compile current list item
                [tmpComp, tmpMap, tmpTaskKeys, level, trialCounter] =...
                    obj.CompileListItem(list, samples(l, :), level,...
                    trialCounter);
%                 % empty storage vars
%                 tmpComp = {};
%                 tmpMap = {};
%                 tmpTaskKeys = {};  
                % append
                comp        = [comp; tmpComp];
                map         = [map; tmpMap];
                taskKey     = [taskKey; tmpTaskKeys];
            end
            
            % if this is the end of the first level (i.e. no more
            % recursion - compilation is complete) then store the
            % results in the list            
            if level == 1
                list.prComp = comp;
                list.prMap = obj.MakeMapChar(map);
                list.prMapList = map;
                list.prTaskKey = taskKey;
                list.IsCompiled = true;                
            end
        end
        
        function [comp, map, taskKey, level, trialCounter] = ...
                CompileListItem(obj, list, sample, level, trialCounter)
            % process list item based on type
            switch lower(sample.Type{1})
                case {'trial', 'function', 'eck'}
                    % check task exists
                    if ~isempty(sample.Task)
                        % get task key
                        taskKey{1} = sample.Task;
                        % check if it has been registered with the presenter
                        if isempty(obj.Tasks(taskKey{1}))
                            error('Task [%s] not found in %s.',...
                                sample.Task{1}, list.Name)
                        end
                    end
                    % check function exists
                    if exist(sample.Target{1}, 'file') ~= 2
                        error('Function [%s] not found in %s.',...
                            sample.Target{1}, list.Name)
                    end
                    % encapsulate data in struct
                    comp{1} = table2struct(sample);
                    % store current list
                    comp{1}.ParentList = list;
                    % write map entry
                    trialCounter = trialCounter + 1;
                    task      = sample.Task{1};
                    if isempty(task)
                        task = '';
                        target = sample.Target{1};
                    else
                        task = sample.Task{1};
                        target = sprintf('(%s)', sample.Target{1});
                    end
                    map{1, 1} = sample.Type{1};
                    map{1, 2} = sprintf('%s %s', task, target);
                    map{1, 3} = level;
                    map{1, 4} = trialCounter;

                case 'nestedlist'
                    % check list exists
                    if isempty(obj.Lists(sample.Target{1}))
                        error('List [%s] not found in %s.',...
                            sample.Target{1}, list.Name)
                    end
                    % recurse - first look up target list, then set
                    % start sample and num sample according to values
                    % in current list
                    nestedList = obj.Lists(sample.Target{1});
%                     if ~isempty(sample.NumSamples(1)) &&...
%                             ~isnan(sample.NumSamples(1))
%                         nestedList.prNumSamples = sample.NumSamples(1);
%                     end
%                     if ~isempty(sample.StartSample(1)) &&...
%                             ~isnan(sample.StartSample(1))
%                         nestedList.prStartSample = sample.StartSample(1);
%                     end
                    
                    % check number of samples in list item. If not
                    % specified then set to empty, which will cause the
                    % CompileListItem method to use the .NumSamples
                    % property of the target list
                    if ~isnan(sample.NumSamples) &&...
                            ~isempty(sample.NumSamples)
                        numSamples = sample.NumSamples;
                    else
                        numSamples = [];
                    end
                    
                    if ~isnan(sample.StartSample) &&...
                            ~isempty(sample.StartSample)
                        startSample = sample.StartSample;
                    else
                        startSample = [];
                    end
                        
                    % call compile method recursively
                    [comp, map, taskKey, trialCounter] =...
                        obj.CompileList(nestedList, level + 1,...
                        trialCounter, numSamples, startSample);
                    % add parent vars
                    parentComp = table2struct(sample); 
                    parentComp = rmfield(parentComp, {'Type', 'Target',...
                        'Task', 'StartSample', 'NumSamples', 'Key'});
                    if ~isempty(parentComp)
                        comp  = cellfun(@(x) catstruct(x, parentComp),...
                            comp, 'uniform', false);
                    end
                    % insert list name as header into map
                    map = [{sample.Type{1}, sample.Target{1},...
                        level}, nan; map];
                    
                otherwise
                    
                    error('Expected trial type to be ''trial'', ''function'', ''eck'', or ''nestedlist''.')
                    
            end
        end
        
        function map_char = MakeMapChar(obj, map, pos)
            if ~exist('pos', 'var') 
                pos = nan;
            end

            % define symbol codes
            open_triangle = char(9655);
            closed_triangle = char(9654);
            down_triangle = char(9661);
%             closed_end_triangle = char(9664);
            tl_corner = char(9487);
            tr_corner = char(9491);
            bl_corner = char(9495);
            br_corner = char(9499);
            horiz = char(9473);
            % convert map to text
            map_char = '';
            tc = 0;
            for m = 1:size(map, 1)
                
                if ~strcmpi(map{m, 1}, 'nestedlist')
                    tc = tc + 1;
                end
                
                % tabs
                tab_char = '';
                for tab = 1:map{m, 3}
                    tab_char = [tab_char, sprintf('   ')];
                end
                bar_char = sprintf('%s', 9475);

                % define separator - if it matches the current pos then use
                % a closed triangle
                    if map{m, 4} == pos
%                     msgbox(sprintf('%d_%d',m,pos))
                    % at position
                    sep = closed_triangle;
                    sep_end = bar_char;
                    item_name = upper(map{m, 2});
%                     item_name = map{m, 2};
                    horiz_item = repmat(horiz, 1, length(item_name) + length(sep) + 4);
                    pos_pre = [tab_char, tl_corner, horiz_item, tr_corner, newline];
                    pos_post = [tab_char, bl_corner, horiz_item, br_corner, newline];
                else
                    % not at position
                    sep = open_triangle;
                    sep_end = '';
                    item_name = map{m, 2};
                    pos_pre = '';
                    pos_post = '';
                end
                
                  % target and type
                if strcmpi(map{m, 1}, 'nestedlist')
                    sep = down_triangle;
%                 else
%                     tc = tc + 1;
                end
                
                % item
                item_char = sprintf(' %s %s ', sep, item_name, sep_end);
                map_char = [map_char, pos_pre, tab_char, bar_char, item_char, newline, pos_post];
            end 
            
        end
        
        function ExecuteList(obj, val, startSample, numSamples)
            % check window is open
            if ~obj.WindowOpen
                error('Window not open.')
            end
            % check session has started
            if ~obj.prSessionStarted
                warning('Cannot execute a list until a session has started.')
%                 error('Cannot execute a list until a session has started.')
            end
            
            % set up list / compile
            
            % check/retrieve list
            list = obj.AssertList(val);
            
            % does list neeed compiling?
            if ~list.IsCompiled
                % compile
                teEcho('Compiling lists...\n');
                [comp, map] = obj.CompileList(val);
                % start at first listitem
                if nargin >= 3
                    startItem = startSample;
                else
                    startItem = 1;
                end
                % log
                obj.AddLog(...
                    'source',   list.Name,...
                    'topic',    'list_management',...
                    'data',     'compiled_list')                
            else
                % retrieve compiled vars from list
                comp = list.prComp;
                map = list.prMap;                                                                                                                                                           
                % start at most recent listitem (can be overridden by input
                % arg)
                if nargin >= 3
                    startItem = startSample;
                else
                    startItem = list.prCompIdx;
                end
                % log
                obj.AddLog(...
                    'source',   list.Name,...
                    'topic',    'list_management',...
                    'data',     'retrieved_compiled_vars')                  
            end
            
            % determine number of samples (default whole list, but can be
            % overridden with numSamples input arg)
            if nargin >= 4
                endItem = startItem + numSamples - 1;
                % bounds correct
                if endItem > size(comp, 1)
                    endItem = size(comp, 1);
                end
            elseif nargin <= 4
                % default
                endItem = size(comp, 1);
            end
            obj.AddLog(...
                'source',   list.Name,...
                'topic',    'list_management',...
                'data',     'list_onset')
            
            % default empty task instance
            thisTask = [];
            
            % execute
            
            % store execution time
            obj.prListExecutionTime = teGetSecs;
            obj.prListExecutionStartSample = startItem;
            
            % clear AOIs
            obj.EyeTracker.AOIs.Clear;
            
            % clear draw buffer
                    obj.ClearDrawBuffer;
            
            % loop and execute
            obj.prCurrentTask = [];
            i = startItem;
            while i <= endItem
                
                % if the .Enabled flag is not set, then skip this trial
                if ~comp{i}.Enabled
                    i = i + 1;
                    continue
                end
                
                % draw map to command window
                obj.DrawMapToCommandWindow(list.prMapList, i)      
                
                % set current trial GUID
                obj.CancelFrameEvents()
                obj.prCurrentTrialGUID = GetGUID;
                
            % here we begin executing an list item. This may be a trial (or
            % ECK trial), or a nested list. First, we set a flag for
            % whether it is one of the two forms of trial
                
                % flag for item type
                isTrial = strcmpi(comp{i}.Type, 'trial');
                isECK = strcmpi(comp{i}.Type, 'ECK');    
                    
            % Keep the current task open across consecutive trials. The
            % cleanup after the loop closes the last task in this range.
                curTask = comp{i}.Task;
                thisTask = obj.Tasks(curTask);
                if (isTrial || isECK) && obj.prSessionStarted
                    teRecordTaskSource(obj.Tracker, thisTask, curTask, ...
                        comp{i}.Target, obj.prCurrentTrialGUID)
                end
                taskIsChanging = ~isempty(curTask) && ...
                    ~isequal(obj.prCurrentTask, curTask);

                % A disabled item cannot start a task or trigger calibration.
                nextItem = i + 1;
                while nextItem <= endItem && ~comp{nextItem}.Enabled
                    nextItem = nextItem + 1;
                end
                hasNext = nextItem <= endItem;
                nextIsDifferent = hasNext && ~isequal(curTask, comp{nextItem}.Task);

                % increment task trial number 
                if isTrial
                    thisTask.TrialNo = thisTask.TrialNo + 1;
                end
                obj.prCurrentTrial = thisTask.TrialNo;   
                
            % if the task has changed, then store this in the prCurrentTask
            % property, and manage stimuli. This involves unloading all
            % stimuli from the previous task, and loading stimuli from the
            % current task
                
                if taskIsChanging
                                        
                    % record previous task
                    oldTask = obj.prCurrentTask;
                    
                    % get the indices of stimuli belonging to both the old
                    % task, and the new task
                    oldStimIdx = strcmpi(obj.Stim.Task, oldTask);
                    newStimIdx = strcmpi(obj.Stim.Task, curTask);
                    
                    % if there was a previous task, send an offset event
                    % for it, and then close any stimuli associated with it
                    if ~isempty(oldTask)
                        
                        % send task offset event
                        obj.AddLog(...
                            'source',   oldTask,...
                            'topic',    'task_change',...
                            'data',     'task_offset')      
                        
                        % close stimuli
                        if any(oldStimIdx)
                            % loop through stim
                            for s = 1:obj.Stim.Count
                                if oldStimIdx(s) 
                                    obj.CloseStim(obj.Stim(s));
                                end
                            end
                        end                        
                        
                    end
                    
                    % if there is a current task, open and prepare it's
                    % stimuli
                    if any(newStimIdx)
                        % loop through stim
                        for s = 1:obj.Stim.Count
                            if newStimIdx(s) && ~obj.Stim(s).isPrepared
                                obj.PrepareStim(obj.Stim(s));
                            end
                        end
                    end
                    
                    % set new task
                    obj.prCurrentTask = curTask;
                    
                    % log task onset
                    obj.AddLog(...
                        'source',   curTask,...
                        'topic',    'task_change',...
                        'data',     'task_onset')
                    
                end       
                
            % Tasks use this prediction to stop music or finish a block.
            % At the end of a partial list the presenter also closes stimuli.
                thisTask.NextTaskWillChange = ~hasNext || nextIsDifferent;

            % is this is a trial (as opposed to a list) send a trial onset 
            % log item
                
                obj.AddLog(...
                    'source',   curTask,...
                    'topic',    'trial_change',...
                    'data',     'trial_onset',...
                    'trialno',  thisTask.TrialNo)                
                
            % perform some updates before executing the current item
            
                % draw task details
                obj.DrawTaskDetails
                
                % update keyboard
                obj.KeyFlush
                obj.KeyUpdate
                
                % update eye tracker
                if obj.EyeTracker.Valid
                    obj.EyeTracker.Update;
                end
                
                % start animating
                if isTrial || isECK
                    obj.Animating = true;
                end
                
            % make a copy of tracker variables (ID etc.) in the variables
            % structure for this item. This ensures a) that this
            % information is available to the trial/list code, and b) that
            % these variables get logged in the trial log data
                
                % gather additional vars for execution
                if obj.Tracker.Valid
                    trackerVars = obj.Tracker.prVariables(:, 1);
                    for v = 1:length(trackerVars)
                        comp{i}.(trackerVars{v}) = obj.Tracker.(trackerVars{v});
                    end
                end
                
            % prepare vars struct. Before a trial is called, this will
            % contain the variables pulled from the compiled list (and so
            % is essentially the 'comp' variable of the list). Store this
            % in the presenter, so that it is available to other methods,
            % for example, this allows the SendEvent method to write
            % timestamps for each event to the struct, without the calling
            % trial function having to pass the struct around manually
                
                trialInput = comp{i};
                trialInput.TrialGUID = obj.CurrentTrialGUID;

                % Normalise list fields before creating the shared handle.
                % ECK and function items retain their original input names.
                if isTrial
                    trialInput = structFieldsToLowercase(trialInput);
                end
                vars = hstruct(trialInput);
                obj.CurrentVariables = vars;
                
            % execute the target function. If the list item is of type
            % 'eck' then first set some variables for backwards
            % compatibility, and rejig the output log data to put it into
            % te2 format. 
            % note that if the HandleTrialErrors property is true then the
            % target will be executed within a try/catch block, so that
            % errors in trial code don't stop the whole session. This can
            % be switched off, usually for debugging purposes, in which
            % case the session will stop on an error. 
            
                onset = teGetSecs;
                switch lower(comp{i}.Type)
                    case 'eck'
                        
                        % copy NumSamples field to NumTrials for backward
                        % compatiblity
                        vars.NumTrials = vars.NumSamples;
                        
                        % make legacy variables on ECK format
                        varTrack = obj.Tracker;
                        varLog = obj.Log;
                        varVars = struct2cell(vars)';
                        varVarNames = fieldnames(vars)';
                        curSample = i;
                        
                        % Only a successful ECK call returns Headings and
                        % Data. Recovered rows are already in TE format.
                        if obj.HandleTrialErrors
                            try
                                result = feval(vars.Target, obj, varTrack, ...
                                    varLog, varVars, varVarNames, curSample);
                                returned = true;
                            catch trialERR
                                vars = obj.WarnOfTrialError(trialERR, vars);
                                returned = false;
                            end
                        else
                            result = feval(vars.Target, obj, varTrack, ...
                                varLog, varVars, varVarNames, curSample);
                            returned = true;
                        end
                        if returned
                            hdr = fixTableVariableNames(result.Headings);
                            vars = cell2struct(result.Data, hdr, 2);
                        end

                    otherwise
                        % Dispatch from the compiled list, independent of field case.
                        target = comp{i}.Target;
                        
                        if obj.FullDebugOutput
                            teEcho('About to execute trial function %s\n', target);
                        end
                        if obj.HandleTrialErrors
                            try
                                vars = feval(target, obj, vars, thisTask);
                            catch trialERR
                                vars = obj.WarnOfTrialError(trialERR, vars);
                            end
                            
                        else
                            % execute without error 
                            vars = feval(target, obj, vars, thisTask);
                        end
                        
                        if obj.FullDebugOutput
                            teEcho('Finished executing trial function\n');
                        end                        
                        
                end
                obj.confirmMetalFrame()
                offset = teGetSecs;
                obj.CancelFrameEvents()
                if ~isempty(obj.prFrames), obj.clearFrames(), end
                
                % stop animating
                if isTrial || isECK 
                    obj.Animating = false;
                end      
                
            % run eye tracker data quality report (if eye tracker is
            % valid). This will append proportion/time looking to the
            % log output
            
                % One handle can hold several rows. Take the snapshot before
                % counting rows so each receives its own trial metadata.
                if isa(vars, 'hstruct'), vars = struct(vars); end
                numItems = numel(vars);
                    
                if obj.EyeTracker.Valid
                    dq = obj.EyeTracker.GetQCMetrics(onset, offset);
                    % if returns empty, there is no data
                    if isempty(dq)
                        dq.looking_prop = nan;
                        dq.looking_time = nan;
                    end
                    % loop through all items and add looking prop and time
                    for it = 1:numItems
                        vars(it).et_looking_prop = dq.looking_prop;
                        vars(it).et_looking_time = dq.looking_time;
                    end
                end

                % append log items returned by each trial to the
                % presenter's log array. General variables (such as the
                % presenter's trial on/offset timestamps and task version)
                % are added to the output before they are appended. This
                % ensures consistentcy of how trials are marked up,
                % regardless of what data the trial code itself stores.                 
                if isTrial || isECK
                    
                    % for each log item, append a timestamp, source and
                    % topic
                    for it = 1:numItems
                        vars(it).timestamp = onset;
                        vars(it).source = curTask;
                        vars(it).topic = 'trial_log_data';
                        % append task version if available - todo this may
                        % need error checking if a task is not current
                        % active 
                        vars(it).TaskVersion = thisTask.VersionString;                        
                    end
                    
                    % if this is a trial, append the presenter's trial
                    % on/offset timestamps. These are rough markers which
                    % can be used for segmentation of a session into trials
                    if isTrial
                        % append trial on/offset
                        for it = 1:numItems
                            vars(it).Presenter_TrialOnset = onset;
                            vars(it).Presenter_TrialOffset = offset;
%                             vars(it).Presenter_TrialNo = thisTask.TrialNo;
                        end
                    end

                    % add all items to log
                    obj.AddLog(vars);
                end
                
                % clear the current variables property, as the contents
                % now refers to the previous trial
                obj.CurrentVariables = struct;
                
                % do some updating (including flushing buffers and saving
                % to disk) UNLESS the task has marked this as unwanted (in
                % which case it will happen on the next change to a task
                % that HAS NOT marked this as unwanted)
                if thisTask.FlushBuffersOnTrialEnd
                    % update keyboard
                    obj.KeyFlush
                    obj.KeyUpdate
                    % flush buffer
                    obj.FlushBuffer
                end
                
                % clear AOIs between trials, unless the task has marked
                % this as unwanted
                if thisTask.ClearAOIsOnTrialEnd
                    obj.EyeTracker.AOIs.Clear;
                end
                
            % is this is a trial (as opposed to a list), send a trial
            % offset event
                
                obj.AddLog(...
                    'source',   curTask,...
                    'topic',    'trial_change',...
                    'data',     'trial_offset')     
                
                % store current list index in list object
                list.prCompIdx = i;
                
                % if exit command sent, exit loop
                if obj.ExitTrialNow
                    obj.EndSession
                    break
                end
                
                % process pause
                if obj.PauseRequested, obj.Pause, end
                
                % process recalib 
                if obj.CalibRequested, obj.ETGetEyesAndCalibrate, end
                
                % Calibrate only when advancing to a different task. At
                % list end there is no following task, and a repeat stays put.
                switch lower(thisTask.TrialEndAction)
                    case 'continue'
                        if nextIsDifferent && obj.ETPosthocCalibrationEnabled && ...
                                teGetSecs - obj.prETPHCLastOffset > obj.ETPosthocCalibrationFrequencySecs
                            obj.ETPosthocCalibration
                        end
                        i = nextItem;
                    case 'repeat'
                        % repeat the current trial - no action needed, we
                        % just don't increment the loop variable and leave
                        % the loop to run again
                    case 'resamplefromlist'
                        error('Not yet implemented')
%                         % choose another (random) sample from the current
%                         % list and add it to the compiled list, in position
%                         % to be executed on the next loop iteration. 
%                         % get list sample
%                         [~, newSample] =...
%                             thisTask.ParentList.SampleFromList([], 1);
%                         % compile
%                         level = comp{i}.level;
%                         trialCounter = thisTask.TrialNo;
%                         [tmpComp, tmpMap] = pres.CompileListItem(...
%                             [], [], [], 
%                         % insert into compiled list
%                         
%                         
%                         i = i + 1;
                end
            end
            
            % clean up
            
            % clear trial GUID
            obj.CancelFrameEvents()
            obj.prCurrentTrialGUID = [];
            
            % clear current task
            if ~isempty(obj.prCurrentTask)
                % close task stimuli
                oldStimIdx = strcmpi(obj.Stim.Task, obj.prCurrentTask);
                if any(oldStimIdx)
                    % loop through stim, open/close according to task
                    for s = 1:obj.Stim.Count
                        if oldStimIdx(s), obj.CloseStim(obj.Stim(s)); end
                    end
                end
                % log task change
                obj.AddLog(...
                    'source',   obj.prCurrentTask,...
                    'topic',    'task_change',...
                    'data',     'task_offset')    
                obj.prCurrentTask = [];
                % flush buffers
                obj.FlushBuffer;
            end      
            
            % reset exit trial now command
            if obj.ExitTrialNow
                obj.ExitTrialNow = false;
                obj.prQuitRequestLevel = 0;
                obj.prReplayQuitLevel = 0;
            end
            
            % clear AOIs
            obj.EyeTracker.AOIs.Clear;
            
            % log list finished
            obj.AddLog(...
                'source',   list.Name,...
                'topic',    'list_management',...
                'data',     'list_offset')
        end
        
        function DrawMapToCommandWindow(obj, map, pos)
        % draw the map of the current compiled list to the command
        % window. This gives the user an indication of where in the
        % list they are. 
        
            % select a portion of the map according to position
            s1 = pos;
            s2 = pos + obj.MapMaximumDisplayHeight - 1;
            % get indices of map rows
            mapIdx = cell2mat(map(:, 4));
            % check that positions are in bounds
            if s2 > max(mapIdx)
                rowsRem = 0;
                s2 = max(mapIdx);
            else
                rowsRem = max(mapIdx) - s2;
            end
            % get indices of map rows
            ms1 = find(mapIdx == s1, 1);
            ms2 = find(mapIdx == s2, 1);
            % chop map
            map = map(ms1:ms2, :);                
            % convert to char
            map_char = obj.MakeMapChar(map, pos);            
            % display
            if obj.ClearCommandWindowDuringListExecution
                clc
            end
            % if not at the first position, display number of trials
            % already executed
            if pos ~= 1
                fprintf('\t+%d...\n', pos)
            end
            disp(map_char)
            % if more trials to come, display the number
            if rowsRem > 0
                fprintf('\t+%d...\n', rowsRem)
            end
            % calculate time elapsed and remaining
            elap_secs = teGetSecs - obj.prListExecutionTime;
            elap_str = datestr(elap_secs / 86400, 'HH:MM:SS');
            elap_num = pos - obj.prListExecutionStartSample;
            if elap_num > 0
                perTrial_secs = elap_secs / elap_num;
                rem_num = max(mapIdx) - pos + 1;
                rem_secs = perTrial_secs * rem_num;
                rem_str = datestr(rem_secs / 86400, 'HH:MM:SS');
                fprintf('\n\n[%d of %d] | Elapsed: %s | Remaining: %s\n',...
                    pos, max(mapIdx), elap_str, rem_str)
            end
        end

        function SaveList(obj, val, path)
            if obj.Lists.Count == 0
                error('No lists defined.')
            end            
            % look up list
            list = obj.Lists(val);
            if isempty(list)
                error('List %s not found.', val);
            end
            try
                save(path, 'list')
            catch ERR
                error('Error saving list. Error was:\n\n%s', ERR.message)
            end
        end
        
        function SaveAllLists(obj, path)
            if obj.Lists.Count == 0
                error('No lists defined.')
            end
            lists = obj.Lists;
            try
                save(path, 'lists')
            catch ERR
                error('Error saving lists. Error was:\n\n%s', ERR.message)
            end
        end
        
        function LoadLists(obj, path)
            if ~exist(path, 'file') 
                error('File %s not found.', path);
            end
            try
                tmp = load(path);
            catch ERR
                error('Error loading lists. Error was:\n\n%s', ERR.message)
            end
            if ~isfield(tmp, 'lists') || ~isa(tmp.lists, 'teListCollection')
                error('Invalid file type - no lists found.')
            end
            if tmp.lists.Count == 0
                error('No lists in loaded collection.')
            end
            % check for unique keys
            if obj.Lists.Count > 0
                keys_current = obj.Lists.Keys;
                keys_loading = tmp.lists.Keys;
                inCurrent = cellfun(@(x) ismember(x, keys_current),...
                    keys_current);
                if any(inCurrent)
                    fprintf(2, '\t%s\n', keys_loading{inCurrent});
                    error('The above list keys already exist in the tePresenter list collection.')
                end
            end
            for l = 1:tmp.lists.Count
                key = tmp.lists.Keys{l};
                obj.Lists.AddItem(tmp.lists.Items(l), key);
            end
            teEcho('Loaded %d lists.\n', tmp.lists.Count);            
        end
        
        function ResetAllLists(obj)
            for l = 1:obj.Lists.Count
                obj.Lists(l).Reset;
            end
        end
        
        function rows = WarnOfTrialError(obj, ERR, vars)
        % Recover the rows published by the task before it was interrupted.
        % A failed feval leaves vars pointing to the original trial input.
        % The task may have replaced CurrentVariables during its cleanup.

            obj.CancelFrameEvents()
            if isa(vars, 'hstruct'), vars = struct(vars); end
            target = 'unknown_trial';
            if isstruct(vars) && ~isempty(vars)
                first = structFieldsToLowercase(vars(1));
                if isfield(first, 'target') && ~isempty(first.target)
                    target = first.target;
                end
            end

            % A typed empty array means that no sounds or trains started.
            % The default fieldless struct outside a trial has no snapshot.
            rows = obj.CurrentVariables;
            if isa(rows, 'hstruct'), rows = struct(rows); end
            if ~isstruct(rows) || (isscalar(rows) && isempty(fieldnames(rows)))
                rows = vars;
            end

            errorFile = '';
            errorLine = NaN;
            if ~isempty(ERR.stack)
                errorFile = ERR.stack(1).file;
                errorLine = ERR.stack(1).line;
            end
            fprintf(2, 'Task Engine error in %s: %s\n', target, ERR.message);
            obj.AddLog('source', target, 'topic', 'trial_error', ...
                'errorid', ERR.identifier, 'errormessage', ERR.message, ...
                'errorfile', errorFile, 'errorline', errorLine);

            for row = 1:numel(rows)
                rows(row).erroridentifier = ERR.identifier;
                rows(row).errormessage = ERR.message;
                rows(row).errorfile = errorFile;
                rows(row).errorline = errorLine;
            end

            % Never continue after an unconfirmed EEG marker. Save the
            % partial rows here because normal trial completion will not run.
            if startsWith(ERR.identifier, {'teMetal:','teSequence:','tePresenter:Unconfirmed'})
                rethrow(ERR)
            end
            eegFailure = startsWith(ERR.identifier, 'RobTTL:') || ...
                ismember(ERR.identifier, {'tePresenter:EEGRelayFailure', ...
                'tePresenter:HeartbeatRelay', 'tePresenter:HeartbeatCodeCollision'});
            if eegFailure
                try
                    for row = 1:numel(rows)
                        rows(row).source = obj.prCurrentTask;
                        rows(row).topic = 'trial_log_data';
                        rows(row).status = 'interrupted_eeg_failure';
                    end
                    obj.AddLog(rows)
                    obj.FlushBuffer
                catch saveError
                    warning('tePresenter:EmergencySaveFailed', '%s', saveError.message)
                end
                rethrow(ERR)
            end
        end

        % event marking
        function when = SendEvent(obj, event, when, type)
        % Buffer exactly once. There is no presentation timestamp yet.
            if nargin>=3 && (ischar(when) || isstring(when)) && strcmp(when,'on_next_refresh')
                if nargin<4, type = []; end
                assert(~obj.prPlaying,'Attach events before starting playback.')
                obj.prFrameEvents{end+1} = teFrameEvent(event,type,false);
                when = NaN;
                return
            end
        % process event sending. The actual sending happens in event
        % relays, so this method gets everything into shape and then passes
        % the event data to one or multple event relays. 
        %
        % the particular event relay can be specified using the 'type'
        % argument. If this is blank then the event will be passed to all
        % registered event relay. Note that some relays cannot handle
        % certain events (e.g. an EEG relay that handles only numeric
        % values from 0-255 can't handle a text label) - in this case they
        % will silently ignore the event. 
        %
        % 'when' is the timestamp at which the event happened. If this is
        % not passed then the current time is used. 'when' gets returned
        % from this method to the calling function. 
        %
        % in addition to sending the event, this method can optionally be
        % passed a 'vars' struct - the variable data that is sent to each
        % task by the presenter, and then used to form a log file. Passing
        % a 'vars' struct to this method means that temporal events (e.g.
        % 'TRIAL_ONSET') will be added to the log data as a variable name
        % and a timestamp. This means that sending, e.g. a trial onset as
        % an event will also log that event label and the timestamp into
        % the log file. 
        
        % if no event relays have been set up, an event can't be sent.
        % Display a warniing and return
            if isempty(obj.EventRelays)
                warning('No event relays defined - event will not be sent.')
                return
            end
        
        % check input args
        
            % check for timestamp, if not passed, use current time
            if nargin <= 2 || isempty(when)
                when = teGetSecs;
            end
            
            % check for type, if not passed, make empty
            if nargin <= 3 
                type = [];
            end
            
            % check input args
            if isempty(event)
                error('Cannot send an empty event.')
            end
            if ~isnumeric(when) || ~isscalar(when) || when < 0
                error('When (timestamp) argument must be a positive numeric scalar.')
            end
            
            if ~isempty(obj.prEEGHeartbeat) && (isempty(type) || strcmpi(type, 'eeg'))
                obj.checkEEGCode(event)
            end

            obj.waitForMarkerFrame(when)
        % if a relay type has not been specified then send to all
        % relays. If it has been passed, then check that the
        % appropriate relay exists and send it to that
            
            timing = obj.PresentationClock;
            if ~isempty(timing), dispatchStart = GetSecs; end
            if isempty(type)
                % no relay specified - send to all
                
                % check that at least one event relay haw been registered
                if isempty(obj.EventRelays)
                    warning('Attempted to send an event but no event relays have been registered. EVENT NOT SENT!')
                end
                % pass to all relays
                cellfun(@(x) x.SendEvent(event, when, obj.prCurrentTask),...
                    obj.EventRelays.Items);
                
            else
                % relay specified - send to that relay
                
                % check format of type (must be char)
                if ~ischar(type)
                    error('''type'' argument must be char (name of event relay).')
                end
                % look up event relay
                er = obj.EventRelays(type);
                % if no event relay is registered, then send to command
                % window with a warning indicating that the event was not
                % sent
                if isempty(er)
                    cprintf('*green',   '\n[');
                    cprintf('*green',   '%.4f', when);
                    cprintf('*green',   '] ');
                    cprintf('red',      'Event relay %s not registered - EVENT NOT SENT\n', type)
                    return
                end
                % pass to requested relay
                er.SendEvent(event, when, obj.prCurrentTask);
                
            end 
            
            if ~isempty(timing)
                timing.Dispatch(obj.prCurrentTask, obj.prCurrentTrialGUID, ...
                    event, type, when, dispatchStart, GetSecs)
            end
            obj.LogEvent(event, when);
            
        end
        
        function when = SendRegisteredEvent(obj, key, when)
        % Buffer exactly once. There is no presentation timestamp yet.
            if nargin>=3 && (ischar(when) || isstring(when)) && strcmp(when,'on_next_refresh')
                assert(~obj.prPlaying,'Attach events before starting playback.')
                obj.prFrameEvents{end+1} = teFrameEvent(key,[],true);
                when = NaN;
                return
            end
        % send an event that has previously been registered with the
        % presenter in the 'Events' property. This allows one event to have
        % data for different types of receiving hardware/software. For
        % example, an event can have a .eeg field, with a value that will
        % only be passed to event relays named 'eeg'. Any relays not
        % specified with a value (such as .eeg) will get the collection key
        % (effectively a text label describing the event) passed to them.
        %
        %   event       can be a text key for lookup in the collection, or
        %               a struct containing event info
        %   
        % All other input arguments are idential to the SendEvent method
        
        % check input args
        
            % check for timestamp, if not passed, use current time
            if nargin <= 2 || isempty(when)
                when = teGetSecs;
            end
            % check input args
            if isempty(key)
                error('Cannot send an empty event.')
            end
            if ~isnumeric(when) || ~isscalar(when) || when < 0
                error('When (timestamp) argument must be a positive numeric scalar.')
            end
            
            obj.waitForMarkerFrame(when)
            % determine event type
            if ischar(key)
                % look up event in collection
                event = obj.Events(key);
                % check it exists
                if isempty(event)
                    error('Event ''%s'' not found in collection.',...
                        key)
                end
            else
                error('''key'' must be a char containing the key to an element in the Events collection.')
            end

            
        % loop through all registered event relays, and attempt to match
        % the relay name to any event types. If found, send the appropriate
        % value to that relay. If not found, send the event label to the
        % relay. 
        
            % warn if no event relays
            if isempty(obj.EventRelays)
                warning('No event relays defined, marker will not be sent.')
            end
            % get all event types from event
            types = fieldnames(event);
            % remove 'task' field (since this is not an event type)
            types(strcmpi(types, 'task')) = [];
            % extract task from event, if present
            if isfield(event, 'task')
                task = event.task;
            else
                task = [];
            end
            if ~isempty(obj.prEEGHeartbeat) && isfield(event, 'eeg')
                obj.checkEEGCode(event.eeg)
            end
            % loop through relays
            for r = 1:obj.EventRelays.Count
                % get relay details
                relay_name = obj.EventRelays.Keys{r};
                relay = obj.EventRelays.Items{r};
                % attempt to match event type to relays
%                 match = find(ismember(relay_name, types));
                match = find(strcmp(types, relay_name));
                if isempty(match)
                    % not matched - pass label to relay
                    eventToSend = key;
                else
                    % matched - pass appropriate value to relay
                    eventToSend = event.(types{match});
                end
                % send event
                timing = obj.PresentationClock;
                if ~isempty(timing), dispatchStart = GetSecs; end
                relay.SendEvent(eventToSend, when, task);
                if ~isempty(timing)
                    timing.Dispatch(obj.prCurrentTask, obj.prCurrentTrialGUID, ...
                        eventToSend, relay_name, when, dispatchStart, GetSecs)
                end
                obj.LogEvent(eventToSend, when);
            end
            
            
        end
        
        function LogEvent(obj, event, when)
        % Store the most recent timestamp for each label on the current
        % trial. The event relay keeps the full sequence, including repeats
        % and cell payloads. Tasks returning several rows own their snapshots.

            if isempty(event) || isempty(obj.CurrentVariables) ||...
                    ~isscalar(obj.CurrentVariables), return, end
        
            % if current event is not a valid field name for the vars
            % struct, attempt to make it. First check for numeric and
            % convert to char
            if isnumeric(event)
                event = num2str(event);
            end

            % we only add chars (text labels, essentially) to the current
            % variables (vars) struct. If the event is char, then check it
            % is a valid matlab variable name, and if not try to fix it. If
            % that doesn't work, then skip adding it by setting even to
            % empty.
            if ~ischar(event)
                
                return
                
            else

                % prefix event with 'ev_'
                event = ['ev_', event];                

                % check it is a valid variable name, if not, attempt to fix
                % it
                if ~isvarname(event)
                    try
                        event = matlab.lang.makeValidName(event);
                    catch ERR
                        event = [];
                    end
                end

                % if the event is not empty (i.e. is valid), add it to current
                % variables. 
                if ~isempty(event)
                    obj.CurrentVariables.(event) = when;
                end

            end
           
        end
        
        % session management
        function StartSession(obj)
        % This is a place for important things to happen at the start of a
        % session. For example, starting the screen recording, timestamping
        % the video, starting the EEG recording, etc. 
        % A list cannot be executed until a session has started, which
        % ensures that all of the housekeeping here is complete before
        % tasks are run
            
        % general checks
        
            % check window open
            if ~obj.prWindowOpen
                error('Window not open.')
            end
            
            % check session not started
            if obj.prSessionStarted 
                error('Session already started.')
            end
            
            % check tracker is valid
            if ~obj.Tracker.Valid
                error('Tracker is not in a valid state.')
            end
            
            % can't start a session if editing a list
            if obj.prEditingList
                error('Cannot start a session whilst editing a list.')
            end
            
            obj.prepareEEGHeartbeat()

            % flush keyboard
            obj.KeyFlush
            obj.KeyUpdate
            
            % Include the software identity even if the session ends early.
            obj.Tracker.Software = teSessionSoftware(obj);
            obj.Tracker.Save
            
            % start diary
            diary(obj.Tracker.Path_Diary)
            
            % message all event relays informing them that the session has
            % started. This allows, for example, NetStation to start an EEG
            % recording when the session starts
            if ~isempty(obj.EventRelays)
                cellfun(@(x) x.StartSession, obj.EventRelays.Items);
            end
            
            % start screen recording
            if obj.prRecordScreen
                obj.StartScreenRecording
            end
            
            % if stamping video, do it now. This will cause a SYNC event to
            % be sent to all event relays. If stamping the video this is
            % what we want, so that the SYNC corresponds to the QR code in
            % the video. If NOT stamping the video, then we still want to
            % send the sync event
            if obj.StampVideoOnSessionStart
                % await user to confirm video is recording
                teTitle(sprintf('Press %s once screen recording has started...',...
                    obj.KB_MOVEON));
                % flush keyboard
                obj.KeyFlush
                obj.KeyUpdate
                % await keypress
                while ~obj.KeyPressed(obj.KB_MOVEON)
                    obj.KeyUpdate
                end              
                % start stamping
                obj.StampForVideo
                teLine;
            else
                % send SYNC event (which normally happens when syncing the
                % video)
                obj.SendRegisteredEvent('SYNC', teGetSecs);
            end
            
            % optionally disable keyboard
            if obj.DisableKeyboardDuringSession
                obj.prSuppressingKeys = true;
                ListenChar(2);
            end
            
            % get teGetSecs and Posix time for reference
            [getSecsBase, posixBase] = GetSecs('AllClocks');
            
            % log relevant info (such as time, screen dimensions etc.)
            obj.prSessionStarted = true;
            obj.prSessionStartTime = getSecsBase;
            if ~isempty(obj.prEEGHeartbeat)
                beat = obj.prEEGHeartbeat;
                obj.AddLog('source', 'tePresenter', 'topic', 'eeg_heartbeat_configuration', ...
                    'run_id', beat.runID, 'interval_seconds', beat.interval, ...
                    'codes', beat.codes, 'sequence', beat.sequence, ...
                    'sequence_seed', beat.seed, 'sequence_version', 'mt19937ar_4096_v1', ...
                    'relay_class', class(beat.relay), 'getsecs', getSecsBase);
            end
            obj.Tracker.SessionStartTime = now;
            obj.AddLog(...
                'source', 'presenter',...
                'topic', 'session',...
                'data', 'session_onset',...
                'getsecstime', getSecsBase,...
                'posixtime', posixBase,...
                'windowlimitsenabled', obj.WindowLimitEnabled,...
                'windowlimits_w', obj.WindowLimitSize(1),...
                'windowlimits_h', obj.WindowLimitSize(2),...
                'drawingsize_w', obj.DrawingSize(1),...
                'drawingsize_h', obj.DrawingSize(2),...
                'resolution_w', obj.Resolution(1),...
                'resolution_h', obj.Resolution(2),...
                'monitorsize_w', obj.MonitorSize(1),...
                'monitorsize_h', obj.MonitorSize(2));
        end
        
        function EndSession(obj)
            obj.CancelFrameEvents()
        % tidy up after a session. Largely this does the opposite of what
        % StartSession does
        
            if ~obj.prSessionStarted
%                 warning('Session not yet started.')
                return
            end
            
            % A failing recorder or relay must not leave input suppressed.
            resumeInput = onCleanup(@() obj.resumeKeyboardInput());

            % end screen recording
            if obj.prCaptureStarted
                obj.StopScreenRecording;
                % finalise
                obj.Echo('Finalizing screen recording...')
                Screen('FinalizeMovie', obj.prCapturePtr);
                obj.Echo('done.\n')
            end
            
            % if stamping video, do it now
            if obj.StampVideoOnSessionStart           
                % start stamping
                obj.StampForVideo
                teTitle('Stop video recording now'); teLine
            end        
            
            % message all event relays informing them that the session has
            % ended
            if ~isempty(obj.EventRelays)
                cellfun(@(x) x.EndSession, obj.EventRelays.Items);
            end
            
            % re-enable keyboard
            clear resumeInput
            obj.Tracker.SessionEndTime = now;
            obj.prEEGHeartbeat = [];
            obj.prSessionStarted = false;
            if obj.EyeTracker.Valid
                obj.EyeTracker.Save(obj.Tracker.Path_EyeTracker)
            end
            
            % get teGetSecs and Posix time for reference
            [getSecsBase, posixBase] = GetSecs('AllClocks'); 
            
            % log session end
            obj.AddLog(...
                'source', 'presenter',...
                'topic', 'session',...
                'data', 'session_offset',...
                'getsecstime', getSecsBase,...
                'posixtime', posixBase)
            
            % calculate session duration
            sesDur = obj.Tracker.SessionEndTime - obj.Tracker.SessionStartTime;
            % echo
            teTitle('Session ended.\n\n');
            teEcho('\tStart time:\t\t\t%s\n', obj.Tracker.SessionStartTimeString);
            teEcho('\tEnd time:\t\t\t%s\n', obj.Tracker.SessionEndTimeString);
            teEcho('\tSession duration:\t\t%s\n', datestr(sesDur, 'HH:MM:SS'));
            teLine
            
            % stop diary
            diary off
            obj.FlushBuffer;
            % The last keyboard gaze samples still belong to the replay.
            if ~isempty(obj.prKeyboardReplay)
                obj.StopKeyboardReplay()
                obj.Tracker.Log = obj.Log;
            end
            obj.Tracker.Save
            obj.StopTiming()
        end
        
        function FlushBuffer(obj)
            obj.confirmMetalFrame()
           
            % update eye tracker buffers
            if obj.EyeTracker.Valid
                % update eye tracker to get freshest gaze data
                obj.EyeTracker.Update
                % increase size of eye tracker buffer
                obj.EyeTracker.FlushBuffer
                % eye tracker AOIs
                for a = 1:obj.EyeTracker.AOIs.Count
                    newSize = obj.EyeTracker.AOIs(a).CONST_DEF_BUFFER_SIZE +...
                        obj.EyeTracker.AOIs(a).prIdx;
                    obj.EyeTracker.AOIs(a).prBuffer(newSize) = nan;
                    obj.AddLog(...
                        'source', 'presenter', 'topic', 'buffering', 'data',...
                        sprintf('Buffer AOI %s increased to %d',...
                        obj.EyeTracker.AOIs.Keys{a}, newSize));                    
                end
            end
            
            % Drain relay buffers before taking the log snapshot to save.
            for er = 1:obj.EventRelays.Count
                relay = obj.EventRelays.Items{er};
                relay.Flush;
            end

            % update tracker
            obj.Tracker.Log = obj.Log;
            obj.Tracker.Lists = obj.Lists;
            obj.Tracker.LastUpdate = now;
            obj.Tracker.RegisteredEvents = obj.Events;

            % save using the fast method - note this will save a serialised
            % copy of the teTracker instance, for about a 10x speed
            % advantage. When the session is ended, this will be
            % overwritten with a non-serialised version
            obj.Tracker.Save('fast')
            if obj.EyeTracker.Valid && ~isempty(obj.Tracker.Path_EyeTracker)
                obj.EyeTracker.Save(obj.Tracker.Path_EyeTracker, 'fast');
            end
            
        end
        
%         function [nowPosix, nowGS] = UpdatePosixOffset(obj)
%         % timestamps are stored in posix format, but in raw form they come
%         % from PTB's teGetSecs function which returns in a time format
%         % with a zero point when the computer was switched on. To enable
%         % converting teGetSecs timestamps to Posix, we need a conversion
%         % factor. This method calculate this and stores it in the
%         % presenter. 
%         
%             % get current time in both teGetSecs and Posix formats
%             [nowGS, nowPosix, ~] = teGetSecs('AllClocks');
% 
%             % calculate the offset between the two
%             obj.PosixTimeOffset = nowPosix - nowGS;
%             
%             % give the posix time conversion offset to the eye tracker
%             obj.EyeTracker.PosixTimeOffset = obj.PosixTimeOffset;
%         end
        
        % log
        function AddLog(obj, varargin)
            % if varargin is a list of fieldname/value pairs, create a
            % struct from it
            if ~all(cellfun(@(x) isstruct(x) || isa(x, 'hstruct'), varargin))
                % build struct
                try
                    % Matlab's struct function interprets fields that are
                    % cell arrays as needing to be converted to a struct
                    % array, with each element of the cell being a field
                    % value on a seperate element of the struct array. To
                    % avoid this, we need to encapsulate the cell in a
                    % nested cell. Detect and do this now.
                    argIsCell = cellfun(@iscell, varargin);
                    argLens = cellfun(@length, varargin);
                    needsFixing = argIsCell & argLens > 1;
                    if any(needsFixing) 
                        warning('dealing witih cell log item - may cause problems.')
                        varargin(needsFixing) = cellfun(@(x) {x},...
                            varargin(needsFixing), 'uniform', false);
                    end
                    % build a struct from the input args, and put it into a
                    % cell array (since this function can support cell
                    % arrays of structs - i.e. multiple log items - the
                    % rest of the code expects a cell).
                    s = {struct(varargin{:})};
                catch ERR
                    error('Invalid log item definition.')
                end
            else
                % Snapshot handle-backed results before splitting trials into
                % rows. Empty result arrays contribute no entries.
                s = {};
                for v = 1:numel(varargin)
                    rows = varargin{v};
                    if isa(rows, 'hstruct'), rows = struct(rows); end
                    if isempty(rows), continue, end
                    if isscalar(rows)
                        s{end + 1} = rows; %#ok<AGROW>
                    else
                        s = [s, structArray2cellArrayOfStructs(rows)]; %#ok<AGROW>
                    end
                end
                if isempty(s), return, end
            end
            % make struct fields lowercase
            s = cellfun(@structFieldsToLowercase, s, 'uniform', false);
            % check each log item has the proper fields
            numItems = length(s);
            for i = 1:numItems
                % if missing, add date, timestamp and trial guid
                if ~isfield(s{i}, 'date'),      s{i}.date       = now;                      end
                if ~isfield(s{i}, 'timestamp'), s{i}.timestamp  = teGetSecs;                  end
                if ~isfield(s{i}, 'trialguid'), s{i}.trialguid  = obj.CurrentTrialGUID;     end
                % if no source field, query the function stack to get the
                % name of the originating function
                if ~isfield(s{i}, 'source')
                    dbs = dbstack;
                    % if called from the command window, dbs will be one
                    % element long, otherwise the source will be in the
                    % second element
                    if length(dbs) == 1
                        s{i}.source = 'command_window';
                    else
                        s{i}.source = dbs(2).name;
                    end
                end
                % topic field required
                if ~isfield(s{i}, 'topic')
                    error('Log items must contain a ''topic'' field.')
                end
%                 % convert teGetSecs format time to posix form
%                 s{i}.timestamp = s{i}.timestamp + obj.PosixTimeOffset;
            end
            % order fields so general vars are at the start
            genVars = {'date', 'timestamp', 'topic', 'source'};
            s = cellfun(@(x) orderfieldssparse(x, genVars), s, 'uniform', false);
            % store in buffer
            for i = 1:numItems
                obj.prLog(obj.prLogIdx:obj.prLogIdx) = s(i);
                obj.prLogIdx = obj.prLogIdx + 1;  
                obj.BufferIncrement('prLog', 'prLogIdx');
                % optionally echo to command window
                if obj.EchoLog
                    disp(s{i})
                end
            end
        end
        
        function Log_listener(obj, ~, eventdata)
            % this listener allows other functions and classes to send a
            % log via the presenter. Simply pass this to the AddLog method.
            obj.AddLog(eventdata.LogItem{:})
        end        
        
        % screen recording
        function StartScreenRecording(obj, filename)
            % check window open
            if ~obj.prWindowOpen
                error('Window not open.')
            end
            % check not recording already
            if obj.prCaptureStarted
                error('Already recording screen.')
            end
            % check filename - if not provided, try to use filename from
            % tracker
            if ~exist('filename', 'var') || isempty(filename)
                if ~obj.Tracker.Valid
                    error('Tracker not valid - cannot get filename for screen recording.')
                else
                    filename = obj.Tracker.Path_ScreenRecording;
                end
            end
            % determine size of capture 
            res = Screen('Rect', obj.ptr);
            w = round(res(3) * obj.ScreenRecordingScale);
            h = round(res(4) * obj.ScreenRecordingScale);
            obj.prCaptureRes = [w, h];
            % open offscreen window for recording to
            obj.prCaptureTexturePtr = Screen('OpenOffscreenWindow',...
                obj.prWindowPtr, [], [0, 0, w, h]);
            % start capture
            filename = sprintf('"%s"', filename);
            obj.prCapturePtr = Screen('CreateMovie', obj.prWindowPtr,...
                filename, w, h, obj.TargetFPS,...
                ':CodecType=x264enc');
%                 ':CodecType=vp8enc');
%                 ':CodecType=x264enc Videoquality=1');
%                                 ':CodecType=huffyuv');

%                 ':CodecType=ffenc_ljpeg');
            obj.prCaptureStarted = true;
            obj.AddLog('source', 'presenter', 'topic',...
                'screen_recording', 'data', 'Screen recording started')
        end
        
        function StopScreenRecording(obj)
            if ~obj.prCaptureStarted
                error('Capture not started.')
            end
            obj.prCaptureStarted = false;
            obj.AddLog('source', 'presenter', 'topic',...
                'screen_recording', 'data', 'Screen recording ended')
        end
        
        function OpenCamera(obj)
            if ~obj.prWindowOpen
                error('Window not open.')
            end
            if obj.prCameraOpen
                error('Camera already open.')
            end
            if isempty(obj.prCameraDeviceID) || isnan(obj.prCameraDeviceID)
                error('Camera device ID not valid.')
            end
            teEcho('Opening webcam...\n');
            obj.prCameraPtr = Screen('OpenVideoCapture',...
                obj.prWindowPtr, obj.prWebcamCaptureDeviceID, [], 1);
            teEcho('Starting webcam capture...\n');
            Screen('StartVideoCapture', obj.prWebcamCapturePtr, obj.CaptureFPS, 1);
            obj.prCameraOpen = true;
        end
        
        % get/set
        
        % debug
        function set.CurrentVariables(obj, val)
            obj.CurrentVariables = val;
            if obj.FullDebugOutput
                teTitle('Update current vars\n\n');
                disp(val)
                teLine
            end
        end
                
        % screen/window
        function set.MonitorNumber(obj, val)
            % check that the requested monitor number is valid
            if ~isnumeric(val)
                error('Monitor number must be numeric.')
            elseif val < 0
                error('Monitor number must be positive.')
            end
            attached = Screen('Screens');
            if val > max(attached)
                error('Requested monitor number is greater than the number of attached monitors (%d)',...
                    max(attached))
            end
            obj.prMonitorNumber = val;
            % if requesting monitor 0 (presumably the one with Matlab on
            % it) in fullscreen WindowMode, check with the user if they are
            % sure, since the screen will occlude the Matlab GUI
            if obj.prMonitorNumber == 0 && strcmpi(obj.prWindowMode, 'fullscreen')
                teLine
                teEcho('You have set MonitorNumber to 0, but WindowMode to ''fullscreen''. This will open a window\nfullscreen on your main monitor. Do you want to set MonoScreenMode\nin order to present stimuli in a small window (y/n)? >');
                resp = input('', 's');
                if instr(lower(resp), 'y')
                    obj.MonoScreenMode = true;
                end
            end
            % recalc mono screen resolution, to ensure we get the aspect
            % ratio correct (i.e. not for a monitor that may have
            % previously been set but which is now being changed)
            obj.calculateMonoScreenResolution
            % if a screen is already open, re-open
            if obj.prWindowOpen
                obj.ReopenWindow;
            end        
            % log
            obj.logMonitor
        end
        
        function val = get.MonitorNumber(obj)
            val = obj.prMonitorNumber;
        end
        
        function val = get.Resolution(obj)
            if obj.WindowOpen
                res = Screen('Rect', obj.ptr);
                val = res([3, 4]);
            else
                val = [nan, nan];
            end
        end
        
        function set.SkipSyncTests(obj, val)
            if val
                Screen('Preference', 'SkipSyncTests', 1);
                Screen('Preference','VisualDebugLevel', 0);
            else
                Screen('Preference', 'SkipSyncTests', 0);
            end
            if obj.prWindowOpen 
                obj.ReopenWindow
            end
            obj.prSkipSyncTests = val;
            % log
            obj.AddLog(...
                'source',           'presenter',...
                'topic',            'synctests',...
                'skipsynctests',    obj.prSkipSyncTests);
        end
        
        function val = get.SkipSyncTests(obj)
            val = obj.prSkipSyncTests;
        end
        
        function set.DisableOpenGLErrorChecking(obj, val)
            if val
                Screen('Preference','ConserveVRAM', 512)
                warning('This may cause unintended behaviour.')
            end
            obj.DisableOpenGLErrorChecking = val;
        end
        
        function val = get.WindowPtr(obj)
            val = obj.ptr;
        end
        
        function val = get.WindowOpen(obj)
            val = obj.prWindowOpen;
        end
        
        function set.MonitorSize(obj, val)
            if ~isvector(val) || length(val) ~= 2
                error('Monitor size must be a two-element col vector.')
            elseif any(val < 1)
                error('Minimum monitor size is [1cm, 1cm].')
            end
            obj.prMonitorSize = val;
            obj.UpdateScaling
            % if window limit open, reopen to get new size
            if obj.prWindowLimitEnabled && obj.WindowOpen
                obj.ReopenDrawPane
            end
        end
        
        function val = get.MonitorSize(obj)
            val = obj.prMonitorSize;
        end
        
        function val = get.DrawingSize(obj)
            % if window limits are enabled, these take precedence (since in
            % theory window limits could cause us to draw to a LARGER pane
            % than the monitor itself). Otherwise, the answer depends on
            % the current DrawingMode. If fullscreen/monoscreenmode then
            % this is the set-at-window-open monitor size. If borderless,
            % we use the calculated-in-UpdateScaling borderless dimensions
            if obj.WindowLimitEnabled
                val = obj.WindowLimitSize;
            else
                switch obj.WindowMode
                    case {'fullscreen', 'monoscreenmode'}
                        val = obj.prMonitorSize;
                    case 'borderless'
                        val = obj.prBorderlessDimensions;
                end
            end
        end
        
        function val = get.DrawingAspectRatio(obj)
            val = obj.DrawingSize(1) / obj.DrawingSize(2);
        end
        
        function set.MonoScreenMode(obj, val)
            if val ~= obj.prMonoScreenMode
%                 % if only one screen attached, mono screen mode is forced
%                 if max(Screen('Screens')) == 0 && ~val
%                     error('Only one screen attached, can only run in mono screen mode.')
%                 end
                % if setting mono screen mode, preview must be in window
                if ~obj.prPreviewInWindow && val
                    obj.prPreviewInWindow = true;
                end
                obj.prMonoScreenMode = val;
                obj.prWindowMode = 'monoscreenmode';
                if obj.prWindowOpen
                    obj.ReopenWindow;
                end
            end
            obj.logMonitor
        end
        
        function val = get.MonoScreenMode(obj)
            val = obj.prMonoScreenMode;
        end
        
        function set.WindowLimitEnabled(obj, val)
            % check that monitor sizes have been defined
            if isempty(obj.MonitorSize)
                error('Monitor size must be set before window limits can be applied.')
            end
            % check if value has changed
            changed = val ~= obj.prWindowLimitEnabled;
            obj.prWindowLimitEnabled = val;
            if changed && obj.WindowOpen, obj.ReopenDrawPane, end
            % update eye tracker with new window limits
            obj.EyeTracker.UpdateWindowLimit(obj.prWindowLimitEnabled,...
                obj.MonitorSize, obj.prWindowLimitSize)
            % log
            obj.logWindowLimits
        end
        
        function val = get.WindowLimitEnabled(obj)
            val = obj.prWindowLimitEnabled;
        end
        
        function set.WindowLimitSize(obj, val)
            if ~isvector(val) || length(val) ~= 2
                error('Window limit size must be a two-element col vector.')
            elseif isempty(obj.MonitorSize)
                % monitor size must be set before window limits can be
               f % applied, since window limits aren't allowed to go beyond
                % the screen size (and we cannot check this until the
                % screen size has been set)
                error('MonitorSize must be set before WindowLimitSize can be set.')
            elseif any(val < 1)
                error('Minimum window limits are [1cm, 1cm].')
            elseif val(1) > obj.MonitorSize(1)
                error('Window limits must be narrower than monitor width.')
            elseif val(2) > obj.MonitorSize(2)
                error('Window limits must be narrower than monitor height.')
            end
            changed = isequal(val, obj.prWindowLimitSize);
            obj.prWindowLimitSize = val;
            if changed && obj.WindowOpen, obj.ReopenDrawPane, end
            % update eye tracker with new window limits
            obj.EyeTracker.UpdateWindowLimit(obj.prWindowLimitEnabled,...
                obj.MonitorSize, obj.prWindowLimitSize)      
            % log
            obj.logWindowLimits        
        end
        
        function val = get.WindowLimitSize(obj)
            val = obj.prWindowLimitSize; 
        end

        function set.WindowLimitBorderColour(obj, val)
            obj.AssertColType(val);
            obj.prWindowLimitBorderColour = val;
            % log
            obj.logWindowLimits            
        end
        
        function val = get.WindowLimitBorderColour(obj)
            val = obj.prWindowLimitBorderColour;
        end
        
        function set.PreviewInWindow(obj, val)
            % check input arg
            if ~islogical(val)
                error('PreviewInWindow property must be logical.')
            end
%             % during MonoScreenMode, PreviewInWindow must be true,
%             % otherwise mono screen and preview would overlap
%             if obj.MonoScreenMode && ~val
%                 warning('During MonoScreenMode, PreviewInWindow must be true.')
%                 obj.prPreviewInWindow = true;
%                 return
%             end
            changed = obj.prPreviewInWindow ~= val;
            obj.prPreviewInWindow = val;
            if changed && obj.prWindowOpen, obj.ReopenPreview; end
        end
        
        function val = get.PreviewInWindow(obj)
            val = obj.prPreviewInWindow;
        end
        
        function set.PreviewMonitorNumber(obj, val)
            % check that the requested monitor number is valid
            if ~isnumeric(val)
                error('Monitor number must be numeric.')
            elseif val < 0
                error('Monitor number must be positive.')
            end
            attached = Screen('Screens');
            if val > max(attached)
                error('Requested monitor number is greater than the number of attached monitors (%d)',...
                    max(attached))
            end
            % if we are not in mono screen mode, preview cannot be on same
            % monitor as main window
            if ~obj.prMonoScreenMode && val == obj.prMonitorNumber
                error('Preview cannot be on same monitor as main window, unless in MonoScreenMode.')
            end
            changed = val ~= obj.prPreviewMonitorNumber;
            obj.prPreviewMonitorNumber = val;
            if changed && obj.WindowOpen, obj.ReopenPreview, end
        end
        
        function val = get.PreviewMonitorNumber(obj)
            val = obj.prPreviewMonitorNumber;
        end
        
        function set.PreviewScale(obj, val)
            if ~isnumeric(val) || ~isscalar(val) || val < .05 ||...
                    val > 1
                error('PreviewScale must be between 0.05 and 1.')
            end
            obj.prPreviewScale = val;
            obj.SetPreviewPositionFromPreset(obj.prPreviewPositionPreset);
            obj.prPreviewScaledFontSize = round(16 / obj.prPreviewScale);
        end
        
        function val = get.PreviewScale(obj)
            val = obj.prPreviewScale;
        end
        
        function set.PreviewPositionPreset(obj, val)
            if ~isequal(val, obj.prPreviewPositionPreset)
                obj.prPreviewPositionPreset = val;
                if obj.WindowOpen
                    obj.ReopenPreview
                end
            end
        end
        
        function val = get.PreviewPositionPreset(obj)
            val = obj.prPreviewPositionPreset;
        end
        
        function val = get.TargetFrameTime(obj)
            if ~obj.prWindowOpen
                val = nan;
            else
                val = Screen('GetFlipInterval', obj.prWindowPtr);
            end
        end
        
        function val = get.TargetFPS(obj)
            val = round(1 / obj.TargetFrameTime);
        end
        
        function val = get.FrameTime(obj)
            if ~obj.prWindowOpen
                val = nan;
            else
                val = obj.prFrameTime;
            end
        end        
        
        function val = get.FPS(obj)
            val = 1 / obj.TargetFrameTime;
        end
        
        function set.Animating(obj, val)
            if ~islogical(val)
                error('Animating property must be logical.')
            else
                if val
%                     obj.Echo('Animation started.\n')
%                     for i = 1:100
%                         obj.RefreshDisplay
%                     end
                else
%                     obj.Echo('Animation stopped.\n')
                end
                if val && ~obj.prAnimating

                    obj.prFirstTimingFrame = true;

                end
                obj.prAnimating = val;
            end
        end
        
        function val = get.Animating(obj)
            val = obj.prAnimating;
        end
        
        function val = get.TimingData(obj)
            % Onset and FlipOffset are absolute TE milliseconds. Draw to
            % StimOnset are offsets from Onset in ms. FrameTime is the
            % interval between main stimulus onsets in ms. Both Missed
            % fields are raw PTB seconds, both beam positions are scanlines.
            % Fields ending in Secs are absolute GetSecs timestamps.
            % PreviewSyncLevel is PTB dontsync (0, 1 or 2), NaN if skipped.
            obj.confirmMetalFrame()
            if obj.prTimingIdx == 1
                val = [];
            else
                dat = obj.prTimingBuffer(1:obj.prTimingIdx - 1, :);
                dat(:, 2:10) = dat(:, 2:10) - dat(:, 1);
                val = array2table(dat, 'variablenames',...
                    obj.CONST_TIMING_VARIABLES);
            end
        end
        
        function val = get.PTBWindowPtr(obj)
            val = obj.prWindowPtr;
        end
        
        function val = get.PreviewWindowPtr(obj)
            val = obj.prPreviewPtr;
        end
        
        function set.PreviewDrawMode(obj, val)
            switch val
                case 'schematic'
                    obj.prDoSchematic = true;
                    obj.prDoComposite = false;
                case 'composite'
                    obj.prDoSchematic = false;
                    obj.prDoComposite = true;
                otherwise
                    error('PreviewDrawMode must be either ''composite'' or ''schematic''.')
            end     
            obj.prPreviewDrawMode = val;                    
        end
        
        function val = get.PreviewDrawMode(obj)
            val = obj.prPreviewDrawMode;
        end
        
        function set.WindowMode(obj, val) 
            
            AssertValueIsInList(val,...
                {'fullscreen', 'borderless', 'monoscreenmode'});
            obj.prWindowMode = val;
            
            % handle the possible selection of monoscreen mode
            if strcmpi(val, 'monoscreenmode')
                obj.prMonoScreenMode = true;
            end

            if obj.prWindowOpen
                obj.ReopenWindow;
            end
            
        end
        
        function val = get.WindowMode(obj)
            val = obj.prWindowMode;
        end
        
        function val = get.BorderlessWindowPosition(obj)
            val = obj.prBorderlessWindowPosition;
        end
        
        function set.BorderlessWindowPosition(obj, val)
            obj.AssertRectType(val);
            obj.prBorderlessWindowPosition = val;
            obj.UpdateScaling;
        end
        
        function val = get.BorderlessPreviewPosition(obj)
            val = obj.prBorderlessPreviewPosition;
        end
        
        function set.BorderlessPreviewPosition(obj, val)
            obj.AssertRectType(val);
            obj.prBorderlessPreviewPosition = val;
%             obj.UpdateScaling;
        end        
                
        % layers
        function set.DrawGazeOnMainWindow(obj, val)
            obj.DrawGazeOnMainWindow = val;
            obj.UpdateLayerVisibility('et_gaze', 'mainWindow', val);
        end
        
        function set.DrawGazeOnPreview(obj, val)
            obj.DrawGazeOnPreview = val;
            obj.UpdateLayerVisibility('et_gaze', 'preview', val);
        end
        
        function set.DrawETFaceOnMainWindow(obj, val)
            obj.DrawETFaceOnMainWindow = val;
            obj.UpdateLayerVisibility('et_face', 'mainWindow', val);
        end
        
        function set.DrawCalibOnMainWindow(obj, val)
            obj.DrawCalibOnMainWindow = val;
            obj.UpdateLayerVisibility('et_calib', 'mainWindow', val);
        end        
        
        function set.DrawCalibOnPreview(obj, val)
            obj.DrawCalibOnPreview = val;
            obj.UpdateLayerVisibility('et_face', 'preview', val);
        end   
        
        function set.DrawTimingOnPreview(obj, val)
            obj.DrawTimingOnPreview = val;
            obj.UpdateLayerVisibility('timing', 'preview', val);
        end           
              
        function set.DrawPreviewOnMainWindow(obj, val)
            obj.DrawPreviewOnMainWindow = val;
            obj.UpdateLayerVisibility('preview', 'mainWindow', val);
        end   
        
        % log
        function val = get.Log(obj)
            val = obj.prLog(1:obj.prLogIdx - 1);
        end
                
        % capture
        function val = get.RecordScreen(obj)
            val = obj.prRecordScreen;
        end
        
        function set.RecordScreen(obj, val)
            if ~islogical(val)
                error('RecordScreen property must be logical.')
            end
%             if ~obj.prRecordScreen && val
%                 % start recording
%                 obj.StartScreenRecording
%             elseif obj.prRecordScreen && ~val
%                 % stop recording
%                 obj.StopScreenRecording
%             end
            obj.prRecordScreen = val;
        end
        
        function val = get.ScreenRecordingScale(obj)
            val = obj.prScreenRecordingScale;
        end
        
        function set.ScreenRecordingScale(obj, val)
            if obj.prCaptureStarted
                error('Cannot change ScreenRecordingScale when a recording is active.')
            end
            if val < .1 || val > 2
                error('ScreenRecordingScale must be between 0.1 and 2.0.')
            end
            obj.prScreenRecordingScale = val;
        end
        
        % drawing
        function set.BackColour(obj, val)
            % check backcolour format
            val = obj.AssertColType(val);
            obj.prBackColour = val;
            if obj.prWindowOpen
                obj.DrawBackColour
            end
        end
        
        function val = get.BackColour(obj)
            val = obj.prBackColour;
        end
        
        function set.EyeTrackerPreviewGazeHistory(obj, val)
            if ~isnumeric(val) || ~isscalar(val) || val < 0 
                error('EyeTrackerPreviewGazeHistory must be a positive numeric scalar.')
            end
            obj.prEyeTrackerPreviewGazeHistory = val;
        end
        
        function val = get.EyeTrackerPreviewGazeHistory(obj)
            val = obj.prEyeTrackerPreviewGazeHistory;
        end
        
        % scaling
        function val = get.CmPerPx(obj)
            if obj.prScalingValid
                val = obj.prCmPerPx;
            else
                val = [nan, nan];
            end
        end
        
        function val = get.PxPerCm(obj)
            if obj.prScalingValid
                val = obj.prPxPerCm;
            else
                val = [nan, nan];
            end
        end
        
        % stim
        function val = get.TexturesInUse(obj)
            val = 0;
            for s = 1:obj.Stim.Count
                if obj.Stim(s).TexturePtr > 0
                    val = val + 1;
                end
            end
        end
        
        function val = get.MoviesInUse(obj)
            val = 0;
            for s = 1:obj.Stim.Count
                if obj.Stim(s).MoviePtr >= 0
                    val = val + 1;
                end
                if obj.Stim(s).Prepared && obj.Stim(s).MoviePtr < 0
                    error('State/ptr mismatch - debug')
                end
            end
        end
        
        function set.SilentMode(obj, val)
            if ~islogical(val) || ~isscalar(val)
                error('SilentMode must be true or false.')
            end
            obj.SilentMode = val;
            if val, warning('Silent mode is on.'); end
        end
        
        % tasks
        function val = get.CurrentTask(obj)
            % look up current task by index
            idx = obj.prCurrentTask;
            if ~isempty(idx)
                val = obj.Tasks{idx}.Name;
            else
                val = 'None';
            end
        end
        
        function val = get.CurrentTrial(obj)
            % look up current trial, if there is one
            val = obj.prCurrentTrial;
            if isempty(val) || isnan(val)
                val = 'None';
            end
        end  
        
        function val = get.CurrentTrialGUID(obj)
            % look up current trial, if there is one
            val = obj.prCurrentTrialGUID;
            if isnan(val)
                val = [];
            end
        end 
        
        % et
        function set.EyeTracker(obj, val)
            obj.EyeTracker = val;
            if isa(val, 'teEyeTracker_replay')
                obj.AddLog('source', 'presenter', 'topic', 'gaze_replay', ...
                    'data', 'synthetic_tracker', 'samplerate', val.SampleRate)
            end
            % tell the eye tracker class the window ptr, so that it can get
            % mouse coords if the eye tracker type is set to mouse
            if strcmpi(obj.EyeTracker.TrackerType, 'mouse')
                obj.EyeTracker.MouseWindowPtr = obj.prWindowPtr;
                obj.EyeTracker.SampleRate = obj.FPS;
            end
            % update eye tracker with new window limits
            obj.EyeTracker.UpdateWindowLimit(obj.prWindowLimitEnabled,...
                obj.MonitorSize, obj.prWindowLimitSize)             

            % give the posix time conversion offset to the eye tracker
%             obj.EyeTracker.PosixTimeOffset = obj.PosixTimeOffset;
        end
        
        function set.ETCalibStartSize(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibStartSize must be a positive numeric scalar.')
            end            
            obj.ETCalibStartSize = val;
        end
        
        function set.ETCalibEndSize(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibEndSize must be a positive numeric scalar.')
            end         
            obj.ETCalibEndSize = val;
        end
        
        function set.ETCalibDurWait(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibDurWait must be a positive numeric scalar.')
            end      
            obj.ETCalibDurWait = val;
        end
        
        function set.ETCalibDurShrink(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibDurShrink must be a positive numeric scalar.')
            end   
            obj.ETCalibDurShrink = val;
        end
        
        function set.ETCalibDurMeasure(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibDurMeasure must be a positive numeric scalar.')
            end   
            obj.ETCalibDurMeasure = val;
        end
        
        function set.ETCalibMoveVelocity(obj, val)
            if ~isscalar(val) || ~isnumeric(val) || val < 0
                error('ETCalibMoveVelocity must be a positive numeric scalar.')
            end   
            obj.ETCalibMoveVelocity = val;
        end
        
        function val = get.ETDriftGridSize(obj)
            val = obj.prETDriftGridSize;
        end
        
        function set.ETDriftGridSize(obj, val)
            % check the input and create drift measurement points in the
            % eye tracker class
            if ~isnumeric(val) || ~isvector(val) || length(val) ~= 2
                error('ETDriftGridSize must be a positive numeric vector of length 2.')
            end
            obj.prETDriftGridSize = val;
            % make grid
            xgs = 1 / (val(1) - 1);
            ygs = 1 / (val(2) - 1);
            [xg, yg] = meshgrid(0:xgs:1, 0:ygs:1);
            % convert to vector of [x, y] coords
            xg = reshape(xg, [], 1);
            yg = reshape(yg, [], 1);
            % drift points have an [x, y] coord and a priorty from 0-1,
            % indicating how urgent it is to measure this point. Initially
            % the corners and centre of the screen are the highest
            % priority, with other points having their priority set as a
            % function of distance from the centre/corners
            pr = zeros(size(xg));
            % find coords nearest to the corners/centre
            highPriorityCoords = [...
                0.10, 0.10  ;...
                0.90, 0.10  ;...
                0.50, 0.50  ;...
                0.10, 0.90  ;...
                0.90, 0.90  ];
            numCoords = size(highPriorityCoords, 1);
            % loop through coords and find nearest
            maxPriority = false(size(pr));
            for c = 1:numCoords
                cx = highPriorityCoords(c, 1);
                cy = highPriorityCoords(c, 2);
                dist = sqrt(((xg - cx) .^ 2) + ((yg - cy) .^ 2));
                nearest = find(dist == min(dist), 1);
                % flag nearest to set max priority later
                maxPriority(nearest) = true;
                % set priority of all others as function of distance
                dist = dist / max(dist);
                pr = mean([pr, dist], 2);
            end
            % now set highest priority, using flag set in previous loop
            pr(maxPriority) = 1;
            % store
            obj.prETDriftPoints = [xg, yg, pr];
        end
        
        % keyboard
        function val = get.ActiveKeyboard(obj)
            val = obj.prActiveKeyboard;
        end
        
        % light patch
        function val = get.LightPatchStatus(obj)
        % if light patch is enabled, read private property to get status
        % (which is true/false = on/off). Otherwise return false
        
            val = obj.LightPatchEnabled && obj.prLightPatchStatus;
            
        end
        
        function set.LightPatchEnabled(obj, val)
            if ~islogical(val) || ~isscalar(val)
                error('''LightPatchEnabled'' must be a logical scalar (true/false).')
            end
            obj.LightPatchEnabled = val;
            obj.UpdateLayerVisibility('light_patch', 'mainWindow', true)
            obj.UpdateLayerVisibility('light_patch', 'preview', true)
        end
        
        function set.LightPatchPositionPreset(obj, val)
            if ~ismember(lower(val), {...
                    'topleft',...
                    'bottomleft',...
                    'topright',...
                    'bottomright'})
                error('Valid LightPatchPositionPreset values are: topleft, bottomleft, topright, bottomright.')
            end
            obj.LightPatchPositionPreset = val;
        end

        % buffering
        function BufferIncrement(obj, propName, idxName)
            % get size and cursor pos of buffer
            curSize = size(obj.(propName), 1);
            curIdx = obj.(idxName);
            % if size is too small...
            changed = curIdx >= curSize;
            if changed
                % calculate new size
                curSize = curSize + obj.CONST_DEF_BUFFER_SIZE;
                % increase
                obj.(propName){curSize} = [];
                % log
                obj.AddLog('source', 'presenter',...
                    'topic', 'buffering', 'data',...
                    sprintf('Buffer %s increased to %d', propName, curSize))
            end
        end
        
        % utilities
        function Echo(obj, varargin)
            msg = teEcho(varargin{:});
            obj.AddLog('data', msg, 'source', 'presenter',...
                'topic', 'echo');            
        end
        
        function ListEditor(obj, listName)
            
            % if a list name was supplied, load it
            if exist('listName', 'var') && ~isempty(listName) 
                list = obj.Lists(listName);
                if isempty(list)
                    error('List ''%s'' not found.', listName);
                else
                    displayList
                end
            else
                list = [];
                listName = [];
            end
            
            % a few semi-local vars - may make these private properties in
            % future 
            isNumArray = [];
            tbl_selRow = [];
            tbl_selCol = [];
                        
            % define controls
            
            % control positions/sizes
            % positions 
            res                 =   get(0, 'ScreenSize');
            pos_fig             =   [0.12, 0.12, 0.75, 0.75];
            pos_figPx           =   round(pos_fig .* repmat(res(3:4), 1, 2));
            pos_pnlCol          =   [0000, 0000, 0250, pos_figPx(4)];
            pos_pnlColW         =   0250 / pos_figPx(3);
            pos_pnlList         =   [pos_pnlColW, 0, 1 - pos_pnlColW, 1];
            pos_pnlListControls =   [0.97, 0.00, 0.03, 1.00];
            pos_pnlListControlsPx = round(pos_pnlListControls .* repmat(pos_figPx(3:4), 1, 2));
            btnTop              =   pos_pnlListControlsPx(4);
            btnSize             =   48;
            pos_btnAddRow       =   [0001, btnTop - (btnSize * 1) - 1, btnSize, btnSize];
            pos_btnDelRow       =   [0001, btnTop - (btnSize * 2) - 1, btnSize, btnSize];
            pos_btnCloneRow     =   [0001, btnTop - (btnSize * 3) - 1, btnSize, btnSize];
            pos_btnAddCol       =   [0001, btnTop - (btnSize * 4) - 1, btnSize, btnSize];
            pos_btnDelCol       =   [0001, btnTop - (btnSize * 5) - 1, btnSize, btnSize];
            pos_btnMoveUp       =   [0001, btnTop - (btnSize * 6) - 1, btnSize, btnSize];
            pos_btnMoveDown     =   [0001, btnTop - (btnSize * 7) - 1, btnSize, btnSize];            
            pos_tbl             =   [0.00, 0.00, 0.97, 1.00];
            pos_lstColl         =   [0.00, 0.50, 1.00, 0.48];
            pos_lblColl         =   [0.00, 0.98, 1.00, 0.02];
            pos_pnlInspect      =   [0.00, 0.00, 1.00, 0.50];
            pos_lblListName     =   [0.02, 0.95, 0.98, 0.05];
            pos_lblCount        =   [0.02, 0.91, 0.98, 0.04];
            pos_lblStart        =   [0.02, 0.87, 0.49, 0.04];
            pos_lblNum          =   [0.02, 0.83, 0.49, 0.04];            
            pos_txtStart        =   [0.49, 0.87, 0.49, 0.04];
            pos_txtNum          =   [0.49, 0.83, 0.49, 0.04];
            pos_lblOrder        =   [0.02, 0.79, 0.49, 0.04];
            pos_popOrder        =   [0.49, 0.79, 0.49, 0.04];    
            
            % make figure
            fig = figure(...
                'name',                 'List Editor',...
                'menubar',              'none',...
                'toolbar',              'none',...
                'resize',               'off',...
                'units',                'normalized',...
                'numbertitle',          'off',...
                'position',             pos_fig);       
            
            % load other icons
            ico_addRow      = loadIcon('ico_addRow.png');
            ico_delRow      = loadIcon('ico_deleteRow.png');
            ico_CloneRow    = loadIcon('ico_cloneRow.png');
            ico_addCol      = loadIcon('ico_addColumn.png');
            ico_delCol      = loadIcon('ico_deleteColumn.png');
            ico_moveUp      = loadIcon('ico_moveUp.png');
            ico_moveDown    = loadIcon('ico_moveDown.png');
            
            function img = loadIcon(file)
                col_bg  = get(fig, 'Color');
                file    = fullfile(obj.CONST_PATH_ICONS, file);
                img     = imread(file, 'BackgroundColor', col_bg);
                img     = imresize(img, [btnSize - 8, btnSize - 8]);
            end
                        
            % make controls
            pnlColl = uipanel(...
                'parent',               fig,...
                'bordertype',           'none',...
                'units',                'pixels',...
                'position',             pos_pnlCol);
            
            pnlList = uipanel(...
                'parent',               fig,...
                'bordertype',           'none',...
                'units',                'normalized',...
                'position',             pos_pnlList);    
            
            pnlListControls = uipanel(...
                'parent',               pnlList,...
                'bordertype',           'none',...
                'units',                'normalized',...
                'position',             pos_pnlListControls);  
            set(pnlListControls, 'units', 'pixels')
            
            btnAddRow = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Add Row',...
                'position',             pos_btnAddRow,...
                'callback',             @btnAddRow_Click,...
                'cdata',                ico_addRow);
            
            btnDelRow = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Delete Row',...
                'position',             pos_btnDelRow,...
                'callback',             @btnDelRow_Click,...
                'cdata',                ico_delRow);
            
            btnCloneRow = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Clone Row',...
                'position',             pos_btnCloneRow,...
                'callback',             @btnCloneRow_Click,...
                'cdata',                ico_CloneRow);
            
            btnAddCol = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Add Column',...
                'position',             pos_btnAddCol,...
                'callback',             @btnAddCol_Click,...
                'cdata',                ico_addCol);
            
            btnDelCol = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Delete Row',...
                'position',             pos_btnDelCol,...
                'callback',             @btnDelCol_Click,...
                'cdata',                ico_delCol);         
            
            btnMoveUp = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Move Row Up',...
                'position',             pos_btnMoveUp,...
                'callback',             @btnMoveUp_Click,...
                'cdata',                ico_moveUp);  
            
            btnMoveDown = uicontrol(...
                'parent',               pnlListControls,...
                'style',                'pushbutton',...
                'tooltipstring',        'Move Row Down',...
                'position',             pos_btnMoveDown,...
                'callback',             @btnMoveDown_Click,...
                'cdata',                ico_moveDown);              
            
            choice_TrialType = {'Trial', 'Function', 'NestedList', 'ECK'};
%             if obj.Tasks.Count == 0
%                 choice_Task = 'char';
%             else
%                 choice_Task = horzcat(obj.Tasks.Functions{:});
%             end
            tbl_colFormat = {...
                [],...               
                'logical',...
                choice_TrialType,... 
                'char',...                                        
                'char',...
                'numeric',...
                'numeric',...
                'char'};
            tbl = uitable(...
                'Data',                 {},...
                'CellSelectionCallback',@tbl_Select,... 
                'CellEditCallback',     @tbl_Edit,...
                'Parent',               pnlList,...
                'Units',                'Normalized',...
                'ColumnName',           {},...
                'ColumnFormat',         tbl_colFormat,...
                'ColumnEditable',       true,...
                'RowName',              [],...
                'RowStriping',          'off',...
                'FontName',             'menlo',...
                'Position',             pos_tbl); 
            
            % get underlying java table object, get its viewport, and store
            % to allow setting selection row later on
            jtbl = findjobj(tbl);
            obj.prListEditorTableVP = jtbl.getViewport.getView;
            
            % flag to disable selection callback when programmatically
            % setting selection
            disableSel = false;
            
            lstColl = uicontrol(...
                'style',                'listbox',...
                'parent',               pnlColl,...
                'units',                'normalized',...
                'position',             pos_lstColl,...
                'FontName',             'menlo',...
                'FontSize',             12,...
                'callback',             @lstColl_Click,...
                'string',               obj.Lists.Keys);
            
            lblColl = uicontrol(...
                'style',                'text',...
                'parent',               pnlColl,...
                'units',                'normalized',...
                'position',             pos_lblColl,...
                'FontSize',             12,...
                'String',               'Loaded lists');
            
            pnlInspect = uipanel(...
                'parent',               pnlColl,...
                'bordertype',           'none',...
                'units',                'normalized',...
                'position',             pos_pnlInspect);
            
            lblListName = uicontrol(...
                'style',                'text',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_lblListName,...
                'FontSize',             16,...
                'FontWeight',           'bold',...
                'foregroundcolor',      [0.30, 0.30, 0.30],...
                'horizontalalignment',  'left',...
                'String',               'No list selected');
            
            lblCount  = uicontrol(...
                'style',                'text',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_lblCount,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'String',               'Count: NaN');
            
            lblNum  = uicontrol(...
                'style',                'text',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_lblNum,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'String',               'Number of Samples');            
            
            txtNum  = uicontrol(...
                'style',                'edit',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_txtNum,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'callback',             @txtNum_Edit,...
                'String',               'NaN');       
            
            lblStart = uicontrol(...
                'style',                'text',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_lblStart,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'String',               'Start Sample');            
            
            txtStart  = uicontrol(...
                'style',                'edit',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_txtStart,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'callback',             @txtStart_Edit,...
                'String',               'NaN');                
            
            lblOrder = uicontrol(...
                'style',                'text',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_lblOrder,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'String',               'Order Type');   
            
            popOrder = uicontrol(...
                'style',                'popupmenu',...
                'parent',               pnlInspect,...
                'units',                'normalized',...
                'position',             pos_popOrder,...
                'FontSize',             12,...
                'FontWeight',           'bold',...
                'horizontalalignment',  'left',...
                'String',               {'Sequential', 'Random'});              
            
            function loadList(newListName)
                if ~strcmpi(listName, newListName)
                    listName = newListName;
                    list = obj.Lists(listName);
                    displayList
                end                
            end
            
            function displayList
                % record previous selection
                oldRowSel = tbl_selRow;
                oldColSel = tbl_selCol;
                % update
                if ~isempty(list)
                    % get data
                    data = table2cell(list.Table);
                    % insert col for icon
                    data = [cell(size(data, 1), 1), data];
                    
                    % format type with colour icons
                    for r = 1:size(data, 1)
                        % format type icon
                        switch lower(data{r, 3})
                            case 'list'
                                hexCol = rgb2hex(obj.COL_ICON_LIST);
                            case 'trial'
                                hexCol = rgb2hex(obj.COL_ICON_TRIAL);
                            case 'function'
                                hexCol = rgb2hex(obj.COL_ICON_FUNCTION);
                            case 'nestedlist'
                                hexCol = rgb2hex(obj.COL_ICON_NESTEDLIST);
                            case 'eck'
                                hexCol = rgb2hex(obj.COL_ICON_ECK);
                        end
                        % apply colour
                        data{r, 1} = [...
                            '<html><table border=0><TR><TC><TD width=10 bgcolor=#',...
                            hexCol, '></TD></TC><TC><TD>', data{r, 1},...
                            '</TD></TC></TR></table></html>'];
                    end
                    
                    % check for vectors/matrices/logicals within the table
                    isNumArray = cellfun(@(x) isnumeric(x) &&...
                        ~isequal(size(x), [1, 1]), data);
                    isLogicalArray = cellfun(@(x) islogical(x) &&...
                        ~isequal(size(x), [1, 1]), data);                    
                    isNumOrLogical = isNumArray | isLogicalArray;
                    numArray2TableCell = @(x) strrep(num2str(x), '  ', ',');
                    data(isNumOrLogical) = cellfun(numArray2TableCell, data(isNumOrLogical),...
                        'uniform', false);
                    
                    tbl.Data = data;
                    tbl.ColumnName =...
                        [' ', list.Table.Properties.VariableNames];
                    
                    % sort out column headers
                    uitableAutoColumnHeaders(tbl, 1.5)
                    
                    % set icon column width
                    tbl.ColumnWidth{1} = 26;
                    
                    % set selected row
                    if ~isempty(oldRowSel)
                        setListSelection(oldRowSel);
                    end
                    tbl_selRow = oldRowSel;
                    
                    % inspector
                    lblListName.String  = list.Name;
                    lblCount.String     = sprintf('Count: %d', list.Count);
                    txtNum.String       = list.NumSamples;
                    txtStart.String         = list.StartSample;
                    popOrder.String     = {'Sequential', 'Random'};
                    if ischar(list.OrderType)
                        switch lower(list.OrderType)
                            case 'sequential'
                                popOrder.Value = 1;
                            case 'random'
                                popOrder.Value = 2;
                        end
                    else
                        popOrder.String = list.Order;
                    end
%                     % try to restore selection
%                     if oldRowSel <= list.Count
%                     end
                end
            end   
            
            function setListSelection(row)
                disableSel = true;
                jtbl = findjobj(tbl);
                v = jtbl.getViewport.getView;
                v.changeSelection(row - 1, 0, false, false);
                v.changeSelection(row - 1, 6, false, true);                
                disableSel = false;
            end
                
            % callbacks
            
            function tbl_Select(h, eventData)
%                 if ~disableSel
                    % get indices
                    if isempty(eventData.Indices)
                        tbl_selRow = [];
                        tbl_selCol = [];
                    else
                        tbl_selRow = eventData.Indices(1);
                        tbl_selCol = eventData.Indices(2);
                    end
                    fprintf('%d\n', tbl_selRow)
%                     setListSelection(tbl_selRow)
%                 end
            end
            
            function tbl_Edit(h, eventData)
                % update internal table
                var = tbl.ColumnName{tbl_selCol};
                % determine data type of destination cell
                dest = list.Table.(var)(tbl_selRow);
                data = tbl.Data(tbl_selRow, tbl_selCol);
                
                % if data is either numeric or logical, then the uitable
                % will have put it into a cell array. This prevents us from
                % storing it back in the teList, so we extract it from the
                % cell array
                destIsNumericOrLogical = isnumeric(dest) || islogical(dest);
                dataIsNumericOrLogical = isnumeric(data{1}) || islogical(data{1});
                if destIsNumericOrLogical && iscell(data) && dataIsNumericOrLogical
                    data = data{1};
                end

                % store
                try
                    list.(var)(tbl_selRow) = data;
                catch ERR
                    switch ERR.message
                        case 'Cannot set StartSample when type is not NestedList or ECK.'
                            tbl.Data(tbl_selRow, tbl_selCol) = {nan};
                            errordlg(ERR.message)
                        otherwise
                            errordlg(ERR.message)
                    end
                end
                list.IsCompiled = false;
            end
            
            function lstColl_Click(h, eventData)
                if isempty(h.Value), return, end
                loadList(obj.Lists(h.Value).Name);
            end

            function btnAddRow_Click(h, eventdata)
                list.AddRow(1, tbl_selRow + 1)
                displayList
            end
            
            function btnDelRow_Click(h, eventdata)
                if isempty(tbl_selRow)
                    errordlg('No row selected', 'Delete Row');
                    return
                end
                try
%                     oldNode = findSelectedTreeNode;
%                     parNode = findTreeNode({'teList', list.Name});
                    list.DeleteRow(tbl_selRow)
                catch ERR
                    rethrow ERR
                end  
                displayList
%                 newSelNode = parNode.getPreviousNode;
%                 parNode.remove(oldNode)
%                 treeModel.reload
%                 tvLists.setSelectedNode(newSelNode);
%                 tvLists.expand(parNode)
            end
            
            function btnCloneRow_Click(h, eventdata)
                if isempty(tbl_selRow)
                    errordlg('No row selected', 'Delete Row');
                    return
                end                  
                answer = inputdlg(...
                    'Number of clones to make', 'Clone Rows', 1, {'1'});
                if isempty(answer)
                    % cancel was clicked
                    return
                else
                    % extract numeric content from string answer
                    num = str2double(answer);
                    % check valid input
                    if isnan(num) || ~isnumeric(num) || ~isscalar(num) 
                        % not numeric
                        errordlg('Value must be numeric.')
                        return
                    elseif num < 1 || num > 100
                        errordlg('Value must be between 1 and 100.')
                        return
                    end
                    list.CloneRow(tbl_selRow, num)
                end
                displayList
            end

            function btnAddCol_Click(h, eventdata)
                var = inputdlg('Enter new variable name', 'Add Variable');
                if ~isempty(var)
%                     try
                        list.AddVariable(var{1})
%                     catch ERR
%                         rethrow ERR
%                     end
                end
                displayList
            end
            
            function btnDelCol_Click(h, eventdata)
                if isempty(tbl_selCol)
                    errordlg('No column selected', 'Delete Column');
                    return
                end
                try
                    list.DeleteVariable(tbl_selCol - 1)
                catch ERR
                    rethrow ERR
                end            
                displayList
            end         
            
            function btnMoveUp_Click(s, eventData)
                if isempty(tbl_selRow)
                    errordlg('No row selected', 'Move Row Up');
                    return
                end
                list.MoveRowUp(tbl_selRow)
                tbl_selRow = tbl_selRow - 1;
                displayList
            end
            
            function btnMoveDown_Click(s, eventData)
                if isempty(tbl_selRow)
                    errordlg('No row selected', 'Move Row Down');
                    return
                end                
                list.MoveRowDown(tbl_selRow)
                tbl_selRow = tbl_selRow + 1;
                displayList
            end
        end
        
        function DrawTestPattern(obj)
            % draws a test pattern of circles and lines. useful for
            % checking that monitor size scaling and window limits are
            % working
            
            col_bg = obj.COL_LABEL_BG;
            col_fg = obj.COL_LABEL_FG;
            
            % background 
%             Screen('FillRect', obj.ptr, col_bg);
            
            % get centre of screen, and smallest dimension (width or
            % height)
            [cx, cy] = obj.DrawingCentre;
            sdim = floor(min([cx, cy]));
            
            % draw ruler lines in 1cm sections. all of this drawing will be
            % in done in cm, then converted to px
            xr = [cx - floor(cx), cy, cx + floor(cx), cy];
            yr = [cx, cy - floor(cy), cx, cy + floor(cy)];
            xr = obj.ScaleRect(xr, 'cm2px');
            yr = obj.ScaleRect(yr, 'cm2px');
            Screen('DrawLine', obj.ptr, col_fg, xr(1), xr(2), xr(3), xr(4));
            Screen('DrawLine', obj.ptr, col_fg, yr(1), yr(2), yr(3), yr(4));
            
            % draw circles in 2cm radii
            radii = 2:2:sdim;
            crect = [cx - radii; cy - radii; cx + radii; cy + radii];
            crect = obj.ScaleRect(crect', 'cm2px')';
            Screen('FrameOval', obj.ptr, col_fg, crect, 2);
            
            % draw ticks at 1cm intervals
            ticks = -sdim + 1:2:sdim - 1;
            xtp = [...
                sort(repmat(cx - ticks, 1, 2));...
                repmat([cy - .3, cy + .3], 1, length(ticks));...
                ];
            ytp = [...
                repmat([cx - .3, cx + .3], 1, length(ticks));...
                sort(repmat(cy - ticks, 1, 2));...
                ];            
            xtp = obj.ScalePoint(xtp', 'cm2px')';
            ytp = obj.ScalePoint(ytp', 'cm2px')';
            Screen('DrawLines', obj.ptr, [xtp, ytp], 4, col_fg);
            
            % draw labels at 1cm intervals along smallest dim
            xlp = [cx - ticks', repmat(cy, length(ticks), 1)];
            xlp = obj.ScalePoint(xlp, 'cm2px');
            for l = 1:length(xlp)
                lab = num2str(ticks(end - l + 1));
                x = xlp(l, 1) + 30;
                y = xlp(l, 2);
                tb = Screen('TextBounds', obj.ptr, lab, x, y);
                x = x - ((tb(3) - tb(1)) / 2);
                y = y - ((tb(4) - tb(2)) / 2);
                Screen('DrawText', obj.ptr, lab, x, y, col_fg);
            end
            ty = 0;
            [~, ~, th] = Screen('DrawText', obj.ptr, 'All sizes in cm.', 0, ty, col_fg);
            ty = ty + th;
            str = sprintf('Monitor number: %d', obj.MonitorNumber);
            [~, ~, th] = Screen('DrawText', obj.ptr, str, 0, ty, col_fg);
            
            ty = ty + th;
            str = sprintf('Monitor dimensions: %.2fcm x %.2fcm',...
                obj.MonitorSize(1), obj.MonitorSize(2));
            [~, ~, th] = Screen('DrawText', obj.ptr, str, 0, ty, col_fg);
            
            ty = ty + th;
            str = sprintf('Drawing pane dimensions: %.2fcm x %.2fcm',...
                obj.DrawingSize(1), obj.DrawingSize(2));
            [~, ~, ~] = Screen('DrawText', obj.ptr, str, 0, ty, col_fg);
            
            ty = ty + th;
            str = sprintf('Monitor resolution: %dpx x %dpx',...
                obj.Resolution(1), obj.Resolution(2));
            [~, ~, ~] = Screen('DrawText', obj.ptr, str, 0, ty, col_fg);            
            
%             [~, ~, th] = Screen('DrawText', obj.ptr, 'All sizes in cm.', 0, ty, col_fg)
        end
        
        function PlotTiming(obj)
            % make figure
            figure(...
                'name',         'Task Engine Presenter Timing Summary',...
                'menubar',      'none',...
                'numbertitle',  'off',...
                'toolbar',      'none',...
                'units',        'normalized',...
                'position',     [0.25, 0.25, 0.50, 0.50]);
            % get timing data
            tab = obj.TimingData;   
            % get max frametime
            ft_max = ceil(max(tab.FrameTime));
            % get missed frame idx
            missed = tab.Missed > 0;
            % get late frames
            late = tab.FrameTime - (obj.TargetFrameTime * 1000) > 1;
            % scatter/hist subplots
            x = tab.Onset - tab.Onset(1);
            numMetrics = 9;
            metric = 2;
            spCounter = 1;
            for i = 1:numMetrics
                subplot(5, numMetrics, spCounter)
                spCounter = spCounter + 1;
                scatter(x, tab{:, metric}, 5);
                hold on
                scatter(x(late), tab{late, metric}, 5, 'm')
                scatter(x(missed), tab{missed, metric}, 5, 'r')
                line([x(1), x(end)], repmat(obj.TargetFrameTime * 1000, 1, 2),...
                    'color', 'g')
                ylim([0, ft_max])
                title(tab.Properties.VariableNames{metric})
                metric = metric + 1;
            end
            metric = 2;
            for i = 1:numMetrics
                subplot(5, numMetrics, spCounter)
                spCounter = spCounter + 1;
                histogram(tab{:, metric}, 20)
                xlim([0, ft_max])
                hold on
                yl = ylim;
                line(repmat(obj.TargetFrameTime * 1000, 1, 2), [yl(1), yl(end)],...
                    'color', 'g')
                metric = metric + 1;
            end
            
            % frame time
            subplot(5, numMetrics, spCounter:spCounter - 1 + numMetrics * 3)
            hold on
            set(gca, 'ColorOrder', distinguishable_colors(numMetrics));
            plot(x, tab{:, 2:2 + numMetrics - 1}, 'linewidth', 2)
            area(x, tab.FrameTime, 'facealpha', .1, 'edgecolor', 'm',...
                'facecolor', 'b', 'LineStyle', '--')
            line([x(1), x(end)], repmat(obj.TargetFrameTime * 1000, 1, 2),...
                'color', 'g', 'linewidth', 2)
            bar(x, missed * ft_max, 'facecolor', 'r', 'linestyle', 'none',...
                'facealpha', .2)
            bar(x, late * ft_max, 'facecolor', 'm', 'linestyle', 'none',...
                'facealpha', .2)
            legend([obj.CONST_TIMING_VARIABLES(2:2 + numMetrics - 1),...
                'FrameTime', 'Target', 'Missed', 'Late'], 'location', 'best')

%             % remove FlipData array (since we don't plot this)
%             tab = rmfield(tab, 'FlipData');
%             % get timing variables, calculate number of needed subplots
%             fnames = fieldnames(tab);
%             num = length(fnames) * 2;
%             numSP = numSubplots(num);
%             % time vector for all frames
%             t = tab.FrameL - tab.FrameL(2);
%             % get indices of missed flip deadline
%             missed = obj.prTiming.Missed;
%             % scatter plots
%             for p = 1:num / 2
%                 subplot(numSP(1), numSP(2), p)
%                 scatter(t, tab.(fnames{p}), [], '.')
%                 hold on
%                 scatter(t(missed), tab.(fnames{p})(missed), 100, 'r.')
% %                 ylim([0, obj.TargetFrameTime * 2])
%                 title(fnames{p})
%             end
%             % histograms
%             for p = 1:num / 2
%                 subplot(numSP(1), numSP(2), (num / 2) + p)
%                 histogram(tab.(fnames{p}))
%                 xlim([0, obj.TargetFrameTime * 2])
%                 title(fnames{p})
%             end
        end
        
        function ClearTiming(obj)
            obj.confirmMetalFrame()
            obj.prTimingIdx = 1;
        end
        
        function SetPreviewPositionFromPreset(obj, val)
            % set the preview window position to a useful preset - e.g. top
            % left
            newVal = obj.WindowPositionFromPreset(val, obj.prPreviewScale);
            if ~isequal(newVal, obj.prPreviewPosition)
                obj.prPreviewPosition = newVal;
                if obj.WindowOpen
                    obj.ReopenPreview
                end
            end
        end
        
        function ImportFromRegistry(obj, reg)
            % import tasks
            if ~isempty(reg.Tasks)
                for t = 1:reg.Tasks.Count
                    obj.Tasks.AddItem(reg.Tasks(t), reg.Tasks.Keys{t});
                end
                teEcho('Imported %d tasks from registry.\n',...
                    reg.Tasks.Count);
            end
            % import paths
            if ~isempty(reg.Paths)
                for p = 1:reg.Paths.Count
                    obj.Paths.AddItem(reg.Paths(p), reg.Paths.Keys{p});
                end
                teEcho('Imported %d paths from registry.\n',...
                    reg.Paths.Count);
            end
            % import lists
            if isprop(reg, 'Lists') && ~isempty(reg.Lists)
                for p = 1:reg.Lists.Count
                    obj.Lists.AddItem(reg.Lists(p), reg.Lists.Keys{p});
                end
                teEcho('Imported %d lists from registry.\n',...
                    reg.Lists.Count);
            end
        end
        
        function DrawStimThumbnails(obj)
            if ~obj.WindowOpen
                error('Window not open')
            end
            % check that there are some image/movie stimuli to draw
            if isempty(obj.Stim)
                return
            else
                isImg = cellfun(@(x) x.isImage, obj.Stim.Items);
                isMov = cellfun(@(x) x.isMovie, obj.Stim.Items);
                if ~any(isImg) && ~any(isMov)
                    return
                end
            end
            toDraw = isImg | isMov;
            numThumbs = sum(toDraw);
            % calculate positions
            tb = numSubplots(numThumbs);
            w = obj.DrawingSize(1) / tb(1);
            h = obj.DrawingSize(2) / tb(2);
            x = 0:w:obj.DrawingSize(1) - w;
            y = 0:h:obj.DrawingSize(2) - h;
            border = .2;
            % draw 
            obj.BackColour = [000, 000, 000];
            oldTextSize = Screen('TextSize', obj.ptr, 12);
            row = 1;
            col = 1;
            for s = 1:obj.Stim.Count
                if toDraw(s)
                    % make rect in cm
                    rect = [x(col) + border, y(row) + border,...
                        x(col) + w - border, y(row) + h - border];
                    rect_px = obj.ScaleRect(rect, 'cm2px');
                    % draw thumbnail
                    obj.DrawStim(obj.Stim(s), rect, [], [], true)
                    % draw border
                    Screen('FrameRect', obj.ptr, obj.COL_TE_DARKPURPLE,...
                        rect_px, 3);
                    % draw text
                    txt = obj.Stim.Keys{s};
                    tx = rect_px(1);
                    ty = rect_px(2);
                    Screen('DrawText', obj.ptr, txt, tx, ty,...
                        obj.COL_LABEL_FG, obj.COL_LABEL_BG);                    
                    % process row, col
                    col = col + 1;
                    if col > tb(1)
                        col = 1;
                        row = row + 1;
                    end
                end
            end
            obj.RefreshDisplay;
            Screen('TextSize', obj.ptr, oldTextSize);
        end
        
        function DrawLayerThumbnails(obj)
            if ~obj.WindowOpen
                error('Window not open')
            end
            % check that there are some image/movie stimuli to draw
            if isempty(obj.prLayers)
                return
            end
            layers = copyHandleClass(obj.prLayers);
            keys = layers.Names';
            
            % split into main/preview
            if obj.prDoSchematic
                layers = obj.prLayers.Items;
                idx_preview = cellfun(@(x) strcmpi(x, 'preview'),...
                    layers(:, 8));
                l_main = layers(~idx_preview, :);
                names = obj.prLayers.Names;
                k_main = names(~idx_preview);
                l_preview = layers(idx_preview, :);
                k_preview = names(idx_preview);
            else
                l_main = obj.prLayers.Items;
                k_main = obj.prLayers.Names;
                l_preview = [];
                k_preview = [];
            end
            
            doDrawLayerThumbnails(l_main, k_main, obj.prWindowPtr)
            doDrawLayerThumbnails(l_preview, k_preview, obj.prPreviewPtr)

            function doDrawLayerThumbnails(layers, keys, ptr)
                
                % calculate positions
                numLayers = size(layers, 1);
                tb = numSubplots(numLayers);
                res = Screen('Rect', ptr);
                res = res(3:4);
                w = res(1) / tb(1);
                h = res(2) / tb(2);
                x = 0:w:res(1) - w;
                y = 0:h:res(2) - h;
                border = 20;
                % draw 
                Screen('FillRect', ptr, [000, 000, 000]);
                oldTextSize = Screen('TextSize', ptr, 36);
                row = 1;
                col = 1;
                for s = 1:numLayers
                    % make rect in cm
                    rect_px = [x(col) + border, y(row) + border,...
                        x(col) + w - border, y(row) + h - border];
                    % draw thumbnail
                    Screen('DrawTexture', ptr, layers{s, 1}, [], rect_px)
                    % draw border
                    Screen('FrameRect', ptr, obj.COL_TE_DARKPURPLE,...
                        rect_px, 3);
                    % draw text
                    txt = keys{s};
                    tx = rect_px(1);
                    ty = rect_px(2);
                    Screen('DrawText', ptr, txt, tx, ty,...
                        obj.COL_LABEL_FG, obj.COL_LABEL_BG);                    
                    % process row, col
                    col = col + 1;
                    if col > tb(1)
                        col = 1;
                        row = row + 1;
                    end
                end
                Screen('Flip', ptr);
                Screen('TextSize', ptr, oldTextSize);
                
            end            
            
        end
        
        function val = WindowPositionFromPreset(obj,...
                preset, scale, scaleReference)
            if nargin <= 1
                error('Must provide both a preset and a scale.')
            end
            if ~isnumeric(scale) || ~isscalar(scale) || scale < .05 ||...
                    scale > 1
                error('scale must be between .05 and 1.')
            end
            if ~exist('scaleReference', 'var') || isempty(scaleReference)
                scaleReference = 'drawing';
            end
            % get screen size and calculate screen ar
            res_drawingWindow = [0, 0, obj.Resolution];
            res_monitor = Screen('Rect', obj.MonitorNumber);
%             res_drawingWindow = obj.ScalePoint(obj.DrawingSize, 'cm2px');

            switch obj.WindowMode
                case 'borderless'
                    res_previewWindow = res_drawingWindow;
                otherwise
                    res_previewWindow = Screen('Rect', obj.PreviewMonitorNumber);                    
            end
            % calculate width and height
            switch scaleReference         
                case 'monitor'
                    w = round(res_monitor(3) * scale);
                    h = round(res_monitor(4) * scale);       
                otherwise
                    w = round(res_drawingWindow(3) * scale);
                    h = round(res_drawingWindow(4) * scale);                       
            end
%             w = round(res_drawingWindow(1) * scale);
%             h = round(res_drawingWindow(2) * scale);
            % find x1, y1 from preset
            switch lower(preset)
                case 'topleft'
                    x1 = 0;
                    y1 = 0;
                case 'topright'
                    x1 = res_previewWindow(3) - w;
                    y1 = 0;
                case 'bottomleft'
                    x1 = 0;
                    y1 = res_previewWindow(4) - h;
                case 'bottomright'
                    x1 = res_previewWindow(3) - w;
                    y1 = res_previewWindow(4) - h;
                otherwise
                    error('Invalid preset. Valid presets are: topleft, topright, bottomleft, bottomright.')
            end
            % set x2, y2 using width and height
            x2 = x1 + w;
            y2 = y1 + h;
            val = [x1, y1, x2, y2];
        end

        function AssertValueType(~, val)
            if ~isnumeric(val)
                error('Coordinates must be numeric.')
            end            
            if ~isscalar(val)
                error('Coords argument must be a scalar value.')
            end
        end
         
        function AssertRectType(~, val)
            if ~isnumeric(val)
                error('Coordinates must be numeric.')
            end            
            if size(val, 2) ~= 4
                error('Coords argument must be a four-element vector.')
            end
            if val(3) <= val(1) || val(4) <= val(2)
                % todo this is a warning for now in case it breaks anything
                warning('Impossible rect values, width and/or height is negative.')
            end
        end

        function AssertPointType(~, val)
            warning('This is slow!')
            if ~isnumeric(val)
                error('Coordinates must be numeric.')
            end            
            if size(val, 2) ~= 2
                error('Coords argument must be a two-elements wide.')
            end
        end
        
        function val = AssertColType(~, val)
%             warning('This is slow!')
            val = teAssertColourType(val);
        end
        
        function list = AssertList(obj, val)
            % val can be a list name (char) or a teList instnace -
            % determine which
            if ischar(val)
                list = obj.Lists(val);
                if isempty(list)
                    error('List named %s not found.', val)
                end
            elseif isa(val, 'teList')
                list = val;
            else
                error('Must specify a list name or teList object.')
            end
        end
        
        function SelfTest(obj)
            % paths
            if ~exist(obj.CONST_PATH_ET, 'dir')
                error('''eyetracker'' folder not found: %s.',...
                    obj.CONST_PATH_ET)
            end
            if ~exist(obj.CONST_PATH_ICONS, 'dir')
                error('''icons'' folder not found: %s.',...
                    obj.CONST_PATH_ICONS)
            end
            % classes
            reqClasses = {...
                'teEyeTracker',...
                'teCollection',...
                'teList',...
                'teListCollection',...
                'teLogEventData',...
                'teEventCollection',...
                'teLayers',...
                'teStim',...
                'teTask',...
                'teTracker'};
            classesFound = cellfun(@(x) exist(x, 'class') == 8, reqClasses);
            if ~all(classesFound)
                fprintf('Missing TaskEngine2 classes:\n\n')
                fprintf('\t%s\n', reqClasses{~classesFound})
                error('Missing classes - check TaskEngine2 installation.')
            end
        end
        
        function visible = hasAOIOverlay(obj)
        % An empty collection ends the overlay even if gaze is still valid.
            visible = obj.DrawAOIsOnPreview && obj.EyeTracker.Valid && ...
                obj.EyeTracker.HasGaze && obj.EyeTracker.AOIs.Count > 0;
        end

        function doComposite(obj, ptr_dest, drawField, schematicFocus)
            
            % schematicField is the field in the layers collection that is
            % either empty, 'main', or 'preview'. When PreviewDrawMode is
            % 'schematic', we cannot draw the same texture to both the main
            % and preview windows. 'schematicField' tells Task Engine which
            % window to choose if it can't do both. We also pass
            % 'schematicFocus' ['main'/'preview'] to this method, which is 
            % indicates whether we are compositing to the main or preview
            % window. Note that if 'schematicField' is set,
            % 'schematicFocus' cannot be empty, as we would have nothing to
            % compare to. 
            if nargin <= 3
                schematicFocus = [];
            end
            
            layers = obj.prLayers.Items;            
            switch drawField
                case 'drawOnWindow'
                    idx_draw = logical(cell2mat(layers(:, 4)));
                case 'drawOnPreview'
                    idx_draw = logical(cell2mat(layers(:, 5)));
            end
            if isempty(layers), return, end
            
            % The texture survives task changes. Omit it immediately after
            % AOIs are cleared, including on frames that skip DrawAOIs.
            names = obj.prLayers.Names;
            aoi = strcmp(names,'et_aois');
            if any(idx_draw(aoi)) && ~obj.hasAOIOverlay()
                idx_draw(aoi) = false;
            end

            layers = layers(idx_draw, :);
            pos = layers(:, 7);
            sChoice = layers(:, 8);
            names = names(idx_draw);
            layers = [cell2mat(layers(:, 1:3)), cell2mat(layers(:, 4:5)), cell2mat(layers(:, 6))];

            rect_dest = Screen('Rect', ptr_dest);

            numLayers = size(layers, 1);
            for l = 1:numLayers
                
                % if using schematic preview drawing, we can't draw to both
                % the main window and the preview. If a 'schematicField'
                % option has been passed, compare this to 'schematicFocus'
                % to determine whether we should draw this layer or not
                if isequal(obj.PreviewDrawMode, 'schematic') &&...
                    ~isequal(sChoice{l}, schematicFocus)
                    continue
                end
                
                rect_src = [0, 0, layers(l, 2), layers(l, 3)];
                if ~isequal(rect_src, rect_dest)
                    rect = teRectFromPreset(rect_src, rect_dest, pos{l});
                else
                    rect = [];
                end
                Screen('DrawTexture', ptr_dest, layers(l, 1), rect_src, rect);        
%                 teEcho('Drew layer %s to %s\n', names{l}, sChoice{l});
            end
            
        end
        
        function SummariseLayers(obj)
%             if isempty(obj.prLayers), return, end
%             items = obj.prLayers.Items;
%             items = cellfun(@struct, items, 'UniformOutput', false);
%             s = horzcat(items{:});
%             tab = struct2table(struct(s));
%             tab.layer = obj.prLayers.Keys';
%             tab = movevars(tab, 'layer', 'before', 1);
%             disp(tab)

            % split into main/preview
            if obj.prDoSchematic
                layers = obj.prLayers.Items;
                idx_preview = cellfun(@(x) strcmpi(x, 'preview'),...
                    layers(:, 8));
                l_main = layers(~idx_preview, :);
                l_preview = layers(idx_preview, :);
            else
                l_main = obj.prLayers.Items;
                l_preview = [];
            end
            
            doDraw(l_main, obj.prWindowPtr)
            doDraw(l_preview, obj.prPreviewPtr)

            function doDraw(layers, ptr)
                
                num = size(layers, 1);
                nsp = numSubplots(num);
                for l = 1:num
                end
                
            end


        end

        % hidden set/get methods for backward compatibility with ECK
        function val = get.WindowWidthCm(obj)
            val = obj.DrawingSize(1);
        end
        
        function val = get.WindowHeightCm(obj)
            val = obj.DrawingSize(2);
        end
        
        function val = get.WindowWidthLimitCm(obj)
            val = obj.DrawingSize(1);
        end
        
        function val = get.WindowHeightLimitCm(obj)
            val = obj.DrawingSize(2);
        end        
    
    end 
    
    % hidden props and methods for backward compatibilty with ECK and
    % interal tools for Task Engine
    properties (Hidden)
    end
    
    properties (Hidden, Dependent, SetAccess = private)
        WindowWidthLimitCm
        WindowHeightLimitCm
        WindowWidthCm
        WindowHeightCm
    end
    
    methods (Access = private)

        function [lastPress, lastRelease, realQuit] = readKeyboard(obj)
        % Both sources report PTB seconds. During replay only real quit
        % requests pass through, including from a separate operator keyboard.

            realQuit = false;
            [~, ~, ~, lastPress, lastRelease] = KbQueueCheck(obj.prActiveKeyboard);
            if isempty(obj.prKeyboardReplay)
                return
            end

            quit = KbName(obj.KB_QUIT);
            physicalQuit = lastPress(quit);
            operator = obj.prKeyboardAssignment('operator');
            if operator ~= obj.prActiveKeyboard
                [~, ~, ~, operatorPress] = KbQueueCheck(operator);
                physicalQuit = max(physicalQuit, operatorPress(quit));
            end
            [lastPress, lastRelease] = obj.prKeyboardReplay.Poll(obj.prKeyboardRole, GetSecs);
            realQuit = physicalQuit > 0;
            lastPress(quit) = max(lastPress(quit), physicalQuit);
        end

        function processKeyboardCommands(obj, realQuit)
        % Apply session shortcuts to the same poll that tasks can query.

            % quit request - by default this is 'q' and needs to be pressed
            % twice, so as to avoid accidental keypresses
            if obj.KeyPressed(obj.KB_QUIT)

                % A script must never supply the second half of a physical
                % confirmation, or leave a live quit request behind.
                if isempty(obj.prKeyboardReplay) || realQuit
                    obj.prQuitRequestLevel = obj.prQuitRequestLevel + 1;
                    level = obj.prQuitRequestLevel;
                else
                    obj.prReplayQuitLevel = obj.prReplayQuitLevel + 1;
                    level = obj.prReplayQuitLevel;
                end
                switch level

                    case 1
                        % present message
                        teTitle(sprintf('Quit Requested. Press %s a second time to confirm',...
                           obj.KB_QUIT));
                        teLine;
                        % send event
                        obj.AddLog(...
                            'source',   'presenter',...
                            'topic',    'housekeeping',...
                            'data',     'FIRST_QUIT_REQUEST')

                    case 2
                        % actually quit
                        teTitle('Quitting, waiting for tasks to finish...');
                        teLine;
                        % set exit trial now flag, which all tasks should
                        % respect. this will cause any loops to exit. If
                        % tasks don't respect this flag then we have to
                        % wait until the end of the current trial before a
                        % quit will happen
                        obj.ExitTrialNow = true;
                        % send event
                        obj.AddLog(...
                            'source',   'presenter',...
                            'topic',    'housekeeping',...
                            'data',     'SECOND_QUIT_REQUEST')
                end

            end

            % check for pause request
            if obj.KeyPressed(obj.KB_PAUSE)
                ov = obj.PauseRequested;
                obj.PauseRequested = ~obj.PauseRequested;
                if obj.PauseRequested && ~ov
                    teTitle('Pause requested, waiting for trial to end...'); teLine
                elseif ~obj.PauseRequested && ov
                    teEcho('Pause request cancelled\n');
                end
            end

            % check for calib request
            if obj.KeyPressed(obj.KB_ET_RECALIBRATE)
                ov = obj.CalibRequested;
                obj.CalibRequested = ~obj.CalibRequested;
                if obj.CalibRequested && ~ov && ~obj.Paused
                    teTitle('Recalibration requested, waiting for trial to end...'); teLine
                elseif ~obj.CalibRequested && ov
                    teEcho('Recalibration request cancelled\n');
                end
            end

            % check for attention grabber
            if obj.KeyPressed(obj.KB_ATTGRAB_A)
                obj.PlayAuditoryAttentionGetter
            end
            if obj.KeyPressed(obj.KB_ATTGRAB_V)
                obj.PlayVisualAttentionGetter
            end

        end

        function createKeyboardQueue(obj, dev)
        % SwitchKeyboard and interactive assignment can use several devices.

            KbQueueCreate(dev);
            if ~ismember(dev, obj.prKeyboardQueues)
                obj.prKeyboardQueues(end + 1) = dev;
            end
        end

        function resumeKeyboardInput(obj)
            if obj.prSuppressingKeys
                ListenChar(0)
                obj.prSuppressingKeys = false;
            end
        end

        function releaseRuntime(obj)
        % Only release queues we created. PTB preferences outlive the windows.

            restorePrefs = onCleanup(@() obj.restorePreferences());
            if ~isempty(obj.PresentationClock)
                try
                    obj.StopTiming()
                catch err
                    warning('tePresenter:TimingSave','%s',err.message)
                end
            end
            obj.resumeKeyboardInput
            for dev = obj.prKeyboardQueues
                try
                    KbQueueRelease(dev)
                catch err
                    warning('tePresenter:KeyboardRelease', ...
                        'Could not release keyboard %d. %s', dev, err.message)
                end
            end
            obj.prKeyboardQueues = [];
            obj.prKeyboardReplay = [];
            obj.prKeyboardRole = [];
            obj.prKB_empty = true;
            obj.prActiveKeyboard = [];

            if ~isempty(obj.prWindowPriority)
                obj.releaseWindows
            end
        end

        function restorePreferences(obj)
            prefs = fieldnames(obj.prInitialPreferences);
            for k = 1:numel(prefs)
                Screen('Preference', prefs{k}, obj.prInitialPreferences.(prefs{k}));
            end
        end

        function [routes, codes] = prepareFrameEvents(obj, items)
        % Resolve registered payloads before committing the participant frame.
            capacity = numel(items)*obj.EventRelays.Count;
            routes = cell(1,capacity);
            codes = zeros(capacity,1);
            n = 0;
            hardwareCount = 0;
            for i = 1:numel(items)
                item = items{i};
                task = obj.prCurrentTask;
                if item.registered
                    registration = obj.Events(item.event);
                    assert(~isempty(registration),'Unknown registered event "%s".',item.event)
                    task = [];
                    if isfield(registration,'task'), task = registration.task; end
                end
                matched = false;
                for j = 1:obj.EventRelays.Count
                    name = obj.EventRelays.Keys{j};
                    if ~isempty(item.type) && ~strcmpi(item.type,name), continue, end
                    matched = true;
                    value = item.event;
                    if item.registered && isfield(registration,name)
                        value = registration.(name);
                    end
                    if strcmpi(name,'eeg') && ~isempty(obj.prEEGHeartbeat)
                        obj.checkEEGCode(value)
                    end
                    relay = obj.EventRelays.Items{j};
                    hardware = isa(relay,'teEventRelay_MetalSerial');
                    if hardware
                        assert(obj.MetalActive && strcmpi(name,'eeg'), ...
                            'The native serial relay requires Metal and the eeg key.')
                        if ~isnumeric(value), continue, end
                        validateattributes(value,{'numeric'},{'scalar','real','integer','>=',1,'<=',255})
                        hardwareCount = hardwareCount+1;
                        codes(hardwareCount) = double(value);
                    end
                    route = struct;
                    route.relay = relay;
                    route.name = name;
                    route.value = value;
                    route.task = task;
                    route.hardware = hardware;
                    n = n+1;
                    routes{n} = route;
                end
                assert(matched,'No matching event relay for a buffered marker.')
            end
            routes = routes(1:n);
            codes = codes(1:hardwareCount);
        end

        function dispatchFrameEvents(obj, routes, when, slot)
        % A native write is recorded exactly once. MATLAB must never re-send it.
            assert(isfinite(when) && when>0,'No valid time for a buffered marker.')
            index = 0;
            for j = 1:numel(routes)
                r = routes{j};
                try
                    if r.hardware
                        if index == 0, receipt = teMetal('receipt',slot); end
                        index = index + 1;
                        assert(receipt(1,index)==r.value && receipt(3,index)>0, ...
                            'Missing or mismatched serial write.')
                        before = receipt(2,index);
                        after = receipt(3,index);
                        r.relay.RecordWrite(after)
                    else
                        before = GetSecs;
                        r.relay.SendEvent(r.value,when,r.task);
                        after = GetSecs;
                    end
                catch err
                    failed = MException('tePresenter:EEGRelayFailure', ...
                        'Buffered marker failed on relay %s.',r.name);
                    throw(addCause(failed,err))
                end
                if ~isempty(obj.PresentationClock)
                    obj.PresentationClock.Dispatch(obj.prCurrentTask,obj.prCurrentTrialGUID, ...
                        r.value,r.name,when,before,after)
                end
                obj.LogEvent(r.value,when)
            end
        end

        function resetCapturePatch(obj)
            obj.prLightPatchStatus = false;
        end

        function clearFrames(obj)
        % Captures belong to one playback and one window.
            frames = obj.prFrames;
            obj.prFrames = {};
            for i = 1:numel(frames)
                Screen('Close',frames{i}.preview)
            end
        end

        function finishSequence(obj)
        % Stop outstanding native work on abort, including queued triggers.
            if obj.prPlaying
                teMetal('close')
                obj.prPlaying = false;
            end
            obj.prLightPatchStatus = false;
            obj.clearFrames()
        end

        function waitForMarkerFrame(obj, when)
        % Legacy tasks may pass the last returned onset straight to a
        % hardware relay. Do not emit its pulse before the frame appears.
        % Preserve the supplied event time and log the actual dispatch.
            if obj.prPendingMetalID>0 && when==obj.prPendingReturn && ...
                    any(cellfun(@(r) ~isa(r,'teEventRelay_Log'),obj.EventRelays.Items))
                obj.confirmMetalFrame()
            end
        end

        function confirmMetalFrame(obj)
        % A pending return belongs to exactly one previous timing row.
            frameID = obj.prPendingMetalID;
            if frameID == 0, return, end
            shown = teMetal('wait');
            obj.prPendingMetalID = 0;
            obj.prPendingReturn = nan;
            % Keep the original animation table on confirmed frame times,
            % including when the optional session recorder is disabled.
            k = obj.prPendingTimingRow;
            if k>0
                correctionMs = 1000*(shown-obj.prTimingBuffer(k,29));
                cols = [9 10 12];
                obj.prTimingBuffer(k,cols) = obj.prTimingBuffer(k,cols) + correctionMs;
                obj.prTimingBuffer(k,28:29) = shown;
                obj.prPendingTimingRow = 0;
            end
            if ~isempty(obj.PresentationClock)
                obj.PresentationClock.Confirm(frameID,shown)
            end
        end

        function captureMetalFrame(obj, image)
        % Read the main composite before switching to the preview.
            if image>0, obj.confirmMetalFrame(), end
            Screen('BeginOpenGL', obj.prWindowPtr, 1)
            restore = onCleanup(@() Screen('EndOpenGL', obj.prWindowPtr));
            if image==0
                teMetal('ahead')
            else
                teMetal('capture', image)
            end
        end

        function releaseWindows(obj)
            obj.CancelFrameEvents()
            obj.clearFrames()
        % A window owns its textures. Keep the stimulus data for a possible
        % reopen, but never pass a stale or empty pointer to Screen('Close').

            restoreWindow = onCleanup(@() obj.restoreWindowSettings());
            if obj.MetalActive
                cleanup = onCleanup(@() teMetal('close'));
                obj.confirmMetalFrame()
                clear cleanup
                obj.MetalActive = false;
            end
            windows = Screen('Windows');
            handles = [obj.ptr, obj.CurrentDrawing, obj.prCaptureTexturePtr];
            if ~isempty(obj.prLayers)
                layers = obj.prLayers.Items;
                if ~isempty(layers)
                    handles = [handles, layers{:, 1}];
                end
            end

            % Close media independently of the PTB window count. Another
            % onscreen window can keep the graphics context alive.
            stimuli = obj.Stim.Items;
            for k = 1:numel(stimuli)
                stim = stimuli{k};
                if ~stim.Prepared, continue, end
                obj.prPrepareOnOpen{k} = stim;
                handles = [handles, stim.TexturePtr, stim.PreviewTexturePtr]; %#ok<AGROW>
                if stim.isMovie || stim.isSound
                    if stim.isMovie
                        media = stim.MoviePtr;
                    else
                        media = stim.SoundPtr;
                    end
                    if isfinite(media) && ismember(obj.prWindowPtr, windows)
                        try
                            Screen('CloseMovie', media);
                        catch err
                            warning('tePresenter:MediaRelease', ...
                                'Could not close %s. %s', stim.Filename, err.message)
                        end
                    end
                    if stim.Playing, stim.SetStopped, end
                end
                stim.SetClosed
                stim.PreviewTexturePtr = nan;
            end

            % Closing the last onscreen window also frees PTB's context.
            % Close offscreen resources first, then preview and main.
            handles = intersect(handles, windows);
            if ~isempty(handles), Screen('Close', handles); end
            if ismember(obj.prPreviewPtr, windows)
                Screen('Close', obj.prPreviewPtr);
            end
            if ismember(obj.prWindowPtr, windows)
                Screen('Close', obj.prWindowPtr);
            end
            obj.ptr = [];
            obj.CurrentDrawing = [];
            obj.TaskLayerPtr = [];
            obj.prLayers = [];
            obj.prPreviewPtr = [];
            obj.prWindowPtr = [];
            obj.prCaptureTexturePtr = [];
            obj.prDrawPaneOpen = false;
            obj.prPreviewWindowOpen = false;
            obj.prWindowOpen = false;
            obj.ClearDrawBuffer
            obj.prPTBBufferIdx = 1;
        end

        function restoreWindowSettings(obj)
            Priority(obj.prWindowPriority);
            Screen('Preference', 'ConserveVRAM', obj.prWindowVRAM);
            obj.prWindowPriority = [];
            obj.prWindowVRAM = [];
        end

    end

    methods (Hidden)

        function loadInternalStim(obj, type)
            
            teEcho('Loading internal stimuli...\n');
            
        % check input args and set up paths
        
            if ~exist('type', 'var') || isempty(type)
                type = 'adult';
            end
            path_et = fullfile(obj.CONST_PATH_ET, type);
            path_fixation = fullfile(obj.CONST_PATH_FIXATIONS, type);
            
        % fixation stimuli and attention getters
        
            obj.LoadStim(path_fixation);      
            obj.LoadStim(obj.CONST_PATH_ATTENTION);      

        % eye tracking
        
            % et face
            obj.Stim('et_face_both') = teStim(fullfile(path_et,...
                'et_face_both.png')); 
            obj.Stim('et_face_none') = teStim(fullfile(path_et,...
                'et_face_none.png'));                     
            obj.Stim('et_face_left') = teStim(fullfile(path_et,...
                'et_face_left.png'));                     
            obj.Stim('et_face_right') = teStim(fullfile(path_et,...
                'et_face_right.png'));  
            obj.Stim('et_face_outline') = teStim(fullfile(path_et,...
                'et_face_outline.png'));                        
            % calib point images
            [file_calib, file_names] = findfiles(...
                fullfile([obj.CONST_PATH_ET, filesep,...
                'et_calib_spiral*.png']));
            for f = 1:length(file_calib)
                obj.Stim(file_names{f}) = teStim(file_calib{f});
            end
            % calib point sounds
            [file_calib, file_names] = findfiles(...
                fullfile(obj.CONST_PATH_ET, type,...
                'et_calib_snd*.wav'));
            for f = 1:length(file_calib)
                obj.Stim(file_names{f}) = teStim(file_calib{f});
            end            
            % ©et eyes video
            et_video = teStim(...
                fullfile(path_et, 'et_calib_vid.mp4'));
            et_video.Volume = .6;
            et_video.Loop = true;
            obj.Stim('et_video') = et_video;
            % post-calib images
            obj.Stim('et_image_00001') = teStim(fullfile(path_et,...
                'et_calib_img_00001.png'));
            obj.Stim('et_image_00002') = teStim(fullfile(path_et,...
                'et_calib_img_00002.png'));
            obj.Stim('et_image_00003') = teStim(fullfile(path_et,...
                'et_calib_img_00003.png'));
            obj.Stim('et_image_00004') = teStim(fullfile(path_et,...
                'et_calib_img_00004.png'));
            obj.Stim('et_image_00005') = teStim(fullfile(path_et,...
                'et_calib_img_00005.png'));
            
        end
        
        function prepareInternalStim(obj)
            teEcho('Preparing internal stimuli...\n');
            
            % prepare internal stim in the normal way, which will create
            % separate textures for the preview window
            
                obj.PrepareStim('et_face_both');
                obj.PrepareStim('et_face_none');
                obj.PrepareStim('et_face_left');
                obj.PrepareStim('et_face_right');
                obj.PrepareStim('et_face_outline');
                obj.PrepareStim('et_calib_spiral*')    
                obj.PrepareStim('fix*')
                
                % where hard-coded texture pointers are used for future
                % drawing to these stim, select either the main window (for
                % composite preview drawing) or the preview window (for
                % schematic drawing) pointes
                if obj.prDoComposite
                    obj.prTexture_ETFaceBoth = obj.Stim('et_face_both').TexturePtr;
                    obj.prTexture_ETFaceNone = obj.Stim('et_face_none').TexturePtr;
                    obj.prTexture_ETFaceLeft = obj.Stim('et_face_left').TexturePtr;
                    obj.prTexture_ETFaceRight = obj.Stim('et_face_right').TexturePtr;
                    obj.prTexture_ETFaceOutline = obj.Stim('et_face_outline').TexturePtr;
                elseif obj.prDoSchematic
                    obj.prTexture_ETFaceBoth = obj.Stim('et_face_both').PreviewTexturePtr;
                    obj.prTexture_ETFaceNone = obj.Stim('et_face_none').PreviewTexturePtr;
                    obj.prTexture_ETFaceLeft = obj.Stim('et_face_left').PreviewTexturePtr;
                    obj.prTexture_ETFaceRight = obj.Stim('et_face_right').PreviewTexturePtr;
                    obj.prTexture_ETFaceOutline = obj.Stim('et_face_outline').PreviewTexturePtr;
                end
                    
                obj.prAR_ETFace = obj.Stim('et_face_both').AspectRatio;
                
            % fixations
        end
        
        function initCalibTexture(obj)
            obj.ClearLayer('et_calib');
%             obj.ClearTexture(obj.prETCalibTexture)
            % draw semi-transparent background to dark existing stim
            Screen('FillRect', obj.prLayers('et_calib').ptr, [0, 0, 0, 200]);
        end
        
        function calculateMonoScreenResolution(obj)
            fullScreenRes = Screen('Rect', obj.MonitorNumber);
            obj.MonoScreenResolution = fullScreenRes(3:4) * .3;
        end

        % ECK compatiblity 
        function frames = AnimToFrames(~, anim, numFrames)
            
            frames=zeros(1,floor(numFrames));
            
            for curStep=1:size(anim,1)-1
                
                % work out the first frame that corresponds to the point in
                % time referred to in the current step of the anim block
                stepStartFrame      =   floor((anim(curStep,1)*(numFrames-1))+1);
                stepStartValue      =   anim(curStep,2);
                
                % if the next step is actually the end of the anim
                if curStep+1>size(anim,1)                
                    stepEndFrame    =   stepStartFrame; 
                    stepEndValue    =   stepStartValue;
                else                   
                    stepEndFrame    =   floor(anim(curStep+1,1)*(numFrames-1))+1;                    
                    stepEndValue    =   anim(curStep+1,2);
                end
                
                curStepFrames       =   stepEndFrame-stepStartFrame;
                curStepFrameChange  =   (stepEndValue - stepStartValue) / ...
                                        curStepFrames;
                
                if curStepFrameChange==0
                    
                    frames(stepStartFrame:stepEndFrame)=...
                        repmat(stepStartValue,1,curStepFrames+1);
                    
                else
                    
                    frames(stepStartFrame:stepEndFrame)=...
                        [stepStartValue : curStepFrameChange : stepEndValue];
                
                end
                
            end
            
        end
        
        function val = LookupObjectFromName(obj, ~, name)
            val = obj.Stim(name);
        end
        
        function val = Images(obj)
            % sneaky backward compatibility: this property is no longer
            % meaningful in te2, because all stim are stored in the Stim
            % collection, regardless of type. ECK scripts will call this
            % and pass it to ECKLookupObject and ECKLookupRandomObject.
            % These functions have been rewritten to call Stim.Lookup and
            % Stim.LookupRandom. These calls require the presenter object,
            % not the Images or Sounds collection. So when Images is
            % called, we just return the whole presenter, and the rewritten
            % ECKLookupX will use this to interrogate the Stim collection
            % and return what the ECK script was expecting. See also Sounds
            % and Movie (below)
            val = obj;
        end
        
        function val = Sounds(obj)
            val = obj;
        end
        
        function val = Movies(obj)
            val = obj;
        end
        
        function val = RescaleCmToProp(obj, val)
            % legacy ECK
            if isscalar(val)
                val = obj.ScaleValue(val, 'cm2rel');
            elseif isvector(val) && length(val) == 2
                val = obj.ScalePoint(val, 'cm2rel');
            elseif isvector(val) && length(val) == 4
                val = obj.ScaleRect(val, 'cm2rel');
            end
        end
        
        function val = FlipInterval(obj, val)
            val = obj.TargetFrameTime;
        end
        
        function val = QuitRequested(obj, val)
            if nargin == 2
                error('Setting this backwards compat property is not supported.')
            end
            val = obj.ExitTrialNow;
        end
        
        function val = ImmediateRequest(obj, val)
            if nargin == 2
                error('Setting this backwards compat property is not supported.')
            end
            val = obj.ExitTrialNow;
        end
        
        function DrawImage(obj, varargin)
%             obj.DrawStim(varargin{:})
        end
        
        function val = ScreenOpen(obj)
            val = obj.WindowOpen;
        end
        
        function EEGSendEvent(obj, event, when)
            % this assumes that there is an event realy called 'eeg' that
            % can be used for EEG markers
            obj.SendEvent(event, when, 'eeg');
        end
        
        % logging 
        function logWindowLimits(obj)
            obj.AddLog(...
                'source',       'presenter',...
                'topic',        'windowlimits',...
                'wl_enabled',   obj.prWindowLimitEnabled,...
                'wl_size',      obj.prWindowLimitSize,...
                'wl_bordercol', obj.WindowLimitBorderColour,...
                'drawingsize',  obj.DrawingSize);
        end
        
        function logMonitor(obj)
            obj.AddLog(...
                'source',               'presenter',...
                'topic',                'monitor',...
                'mon_number',           obj.prMonitorNumber,...
                'mon_size',             obj.prMonitorSize,...
                'mon_res',              obj.Resolution,...
                'mon_monoscreenmode',   obj.MonoScreenMode,...
                'drawingsize',  obj.DrawingSize);
        end
        
    end

end

    
    
   %         % destructor
%         function delete(obj)
%             obj.ShutDown
%         end
%             
% %             try
%             
%             % shutdown message
%             cprintf('*cyan', 'Task Engine shutting down...\n')
%             
% %             % close stim
% %             for s = 1:obj.Stim.Count
% %                 switch lower(obj.Stim(s).Type)
% %                     case 'image'
% %                     case 'movie'
% %                         if obj.Stim(s).Playing
% %                             obj.StopStim(obj.Stim(s))
% %                         end
% % %                         if obj.Stim(s).Prepared
% % %                             obj.Echo('Closing %s...\n', obj.Stim.Keys{s})
% % %                             Screen('CloseMovie', obj.Stim(s).MoviePtr);
% % % %                             obj.Stim(s).Close
% % %                         end
% %                     case 'sound'
% %                     otherwise
% %                         warning('Closing stim type %s not yet implemented.',...
% %                             obj.Stim(s).Type)
% %                 end
% %             end
%                         
%             % stop animating
%             if obj.prAnimating
%                 obj.Animating = false;
%             end
%             
%             % end session
%             if obj.prSessionStarted
%                 obj.EndSession
%             end
%             
%             % stop eye tracker
%             obj.EyeTracker.Disconnect
%             delete(obj.EyeTracker)
% %             clear obj.EyeTracker
%             
%             % clear collections etc.
%             delete(obj.Stim)
%             delete(obj.Lists)
%             delete(obj.Log)
%             delete(obj.Tasks)
%             
% %             clear obj.Stim
% %             clear obj.Lists
% %             clear obj.Log
% %             clear obj.Tasks
%             
%             % close screen
%             if obj.prWindowOpen
%                 obj.CloseWindow
%             end
%             
%             % restore previous value of PTB sync tests
%             if ~isempty(obj.prOldSyncTest)
%                 Screen('Preference', 'SkipSyncTests', obj.prOldSyncTest);
%             end
%             
%             % restore previous verbosity setting
%             if ~isempty(obj.prPrevVerbosityFlag)
%                 Screen('Preference', 'Verbosity',...
%                     obj.prPrevVerbosityFlag);
%             end
%             
%             % close any remaining PTB assets
%             Screen('CloseAll')
%             
%             cprintf('*cyan', 'Task Engine shut down.\n')
%             
% %             catch ERR
% % 
% %                 disp(ERR.message)
% %                 
% %             end
%             
%         end



%         function OpenCamera(obj)
%             % check window is open
%             if obj.prCameraWindowOpen
%                 error('Camera window already open.')
%             end
%             % prepare Camera in window setting
%             if obj.prCameraInWindow 
%                 windowOption = kPsychGUIWindow; 
%             else
%                 windowOption = [];
%             end         
%             % if a Camera positon preset has been specified, convert this
%             % to x, y vals now
%             if ~isempty(obj.prCameraPositionPreset)
%                 [x, y] = obj.CameraPositionFromPreset(...
%                     obj.prCameraPositionPreset);
%                 obj.CameraPosition = [x, y];
%             end
%             % calculate resolution. width is specified in
%             % CameraResolutionX, use this to maintain the same aspect
%             % ratio as the drawing pane
%             x = obj.CameraPosition(1);
%             y = obj.CameraPosition(2);
%             res = [x, y, x + obj.CameraResolutionX,...
%                 y + round(obj.CameraResolutionX / obj.DrawingAspectRatio)];
%             % open
%             obj.prCameraWindowPtr = Screen('OpenWindow', obj.prCameraMonitorNumber,...
%                 obj.prBackColour, res, [], 2, 0, [],...
%                 [], windowOption, [0, 0, obj.Resolution]);    
%             % turn on alpha blending 
%             Screen('BlendFunction', obj.prCameraWindowPtr, obj.CONST_ALPHA_BLEND_FACTOR_SRC,...
%                 obj.CONST_ALPHA_BLEND_FACTOR_DEST); 
%             % draw BG colour
%             Screen('FillRect', obj.ptr, obj.prBackColour);
%             obj.prCameraWindowOpen = true;
%         end
%         
%         function CloseCamera(obj)
%             % check window is open
%             if ~obj.prCameraWindowOpen
%                 error('Camera window not open.')
%             end
%             % close Camera window
%             Screen('Close', obj.prCameraWindowPtr)
%             obj.prCameraWindowOpen = false;
%         end
%         
%         function ReopenCamera(obj)
%             obj.CloseCamera
%             obj.OpenCamera
%         end


        
%         function PreviewCameras(obj)
%             if ~obj.WindowOpen
%                 error('Window must be open.')
%             end            
%             % get capture devices
%             dev = Screen('VideoCaptureDevices');
%             if isempty(dev)
%                 error('No cameras found.')
%             end
%             numSP = numSubplots(length(dev));
%             figure
% %             for d = 1:length(dev)
% %                 obj.Echo('\t|Checking device %d of %d...\n', d, length(dev))
% %                 subplot(numSP(1), numSP(2), d)
%                 % open device
% %                 devPtr = Screen('OpenVideoCapture', obj.prWindowPtr,...
% %                     dev(d).DeviceIndex, [], [], [], [], [], 8);
%                 devPtr = Screen('OpenVideoCapture', obj.prWindowPtr,...
%                     [], [], [], [], [], [], 8);
% 
%                 Screen('StartVideoCapture', devPtr, 30, 1);
%                 % get image
%                 [~, ~, ~, img] = Screen('GetCapturedImage',...
%                     obj.prWindowPtr, devPtr);
%                 imagesc(img)
%                 title(sprintf('Device %d (%s)', d, dev(d).DevicePlugin))
% %             end
%         end
        
            
            
        
%         function [x1, y1, x2, y2] = CameraPositionFromPreset(obj, val)
%             % set the preview window position to a useful preset - e.g. top
%             % left
%             [x1, y1, x2, y2] = obj.WindowPositionFromPreset(val,...
%                 obj.prPreviewScale);
%             obj.prCameraPositionPreset = val;
%         end