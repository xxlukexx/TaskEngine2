classdef teEyeTracker_keyboard < teEyeTracker
    
    properties (Dependent)
        MouseWindowPtr
        MouseWindowRes
    end
    
    properties (Access = private)
        prMouseWindowPtr = 10
        prMouseWindowRes 
        prTargetPresenter
        prSampleOrigin
        prNextSample = 0
    end
    
    properties (Constant)
        KB_LOOKING = 'Space'
    end
    
    methods
        
        function obj = teEyeTracker_keyboard(targetPresenter)
        % Use an explicit presenter in functions or the workspace presenter
        % for existing scripts that construct the tracker without arguments.

            obj = obj@teEyeTracker('keyboard');
            if nargin == 0
                targetPresenter = teFindPresenter;
            end
            if ~isa(targetPresenter, 'tePresenter') || ~isscalar(targetPresenter)
                error('teEyeTracker_keyboard:Presenter', 'Supply a single tePresenter.')
            end
            obj.prTargetPresenter = targetPresenter;
            obj.Initialise
        end

        function Initialise(obj)
        % Keyboard gaze uses TE seconds and defaults to 60 Hz.

            if isempty(obj.SampleRate) || isnan(obj.SampleRate)
                obj.SampleRate = 60;
            end
            obj.prET2GS_offset = 0;
            obj.prET2GS_scale = 1;
            obj.Valid = true;
            teEcho(sprintf('using keyboard at nominal refresh rate of %g Hz.\n', ...
                obj.SampleRate));
        end

        function ChangeSampleRate(obj, rate)
        % Continue from the last stored sample if the presenter changes rate.

            if ~isempty(obj.prBufferLastUpdate) && ~isequal(rate, obj.prSampleRate)
                obj.prSampleOrigin = obj.prBufferLastUpdate;
                obj.prNextSample = 1;
            end
            obj.prSampleRate = rate;
        end

        function gaze = UpdateGaze(obj)
        % Holding Space represents central fixation. A released key means
        % there is no valid gaze on screen.

            rate = obj.SampleRate;
            validateattributes(rate, {'numeric'}, {'scalar', 'finite', 'real', 'positive'})
            [time, obj.prSampleOrigin, last] = teGazeSampleTimes( ...
                obj.prSampleOrigin, obj.prNextSample, double(rate), teGetSecs);
            if isempty(time)
                gaze = [];
                return
            end

            % Resolve replay at each scheduled sample, including transitions
            % within a long gap. Live input only provides the current state.
            sampleTimes = teGetSecs(time, 'reverse');
            looking = obj.prTargetPresenter.KeyHeld(obj.KB_LOOKING, sampleTimes);
            xy = nan(numel(time), 2);
            xy(looking, :) = 0.5;
            gaze = teConvertGaze(xy, time, 'xyt', 'taskengine2');
            gaze = obj.StoreNewGaze(gaze);
            obj.prBufferLastUpdate = time(end);
            obj.prNextSample = last + 1;
        end

        function BeginCalibration(~)
            teEcho('Calibration skipped when using keyboard as eye tracker.\n');
        end
        
        function success = ComputeCalibration(~)
            success = true;
            teEcho('Calibration skipped when using keyboard as eye tracker.\n');
        end
        
    end
    
end