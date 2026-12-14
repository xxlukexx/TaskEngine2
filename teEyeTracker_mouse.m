
classdef teEyeTracker_mouse < teEyeTracker
    
    properties (Dependent)
        MouseWindowPtr
        MouseWindowRes
    end
    
    properties (Access = private)
        prMouseWindowPtr = 10
        prMouseWindowRes 
        prSampleOrigin
        prNextSample = 0
    end
    
    methods
        
        % constructor
        function obj = teEyeTracker_mouse
            % call superclass constructor for general et init and set the
            % tracker type to mouse
            obj = obj@teEyeTracker('mouse');            
            obj.Initialise
            
        end
                
        function Initialise(obj)
        % Check PTB and the window before reading mouse coordinates.

            % check for PTB
            try
                AssertOpenGL
            catch ERR
                error('Requires Psychtoolbox, which doesn''t seem to be installed.')
            end
            
            % check we can get a sample from the mouse
            if isempty(obj.MouseWindowPtr)
                error('Must specify a Psychtoolbox window pointer for the screen you want mouse coordinates from.')
            end
            if isempty(obj.MouseWindowRes)
                error('Psychtoolbox window resolution not set, or I could not get it automatically.')
            end
            
            % Use 60 Hz until the presenter supplies the display rate.
            if isempty(obj.SampleRate) || isnan(obj.SampleRate)
                obj.SampleRate = 60;
            end
            
            % set conversion variables for times
            obj.prET2GS_offset = 0;
            obj.prET2GS_scale = 1;
            
            % set valid flag
            obj.Valid = true;
            
            teEcho(sprintf('using mouse at nominal sample rate of %g Hz.\n',...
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
        % Return the samples due at this poll on a regular TE time grid.

            rate = obj.SampleRate;
            if ~isnumeric(rate) || ~isscalar(rate) || ~isreal(rate) || ...
                    ~isfinite(rate) || rate <= 0
                error('teEyeTracker_mouse:InvalidRate', ...
                    'Set a finite positive mouse sample rate before polling.')
            end
            % Keep POSIX seconds in double precision even for a single rate.
            rate = double(rate);
            [mx, my] = GetMouse(obj.prMouseWindowPtr);
            pollTime = teGetSecs;

            % Sample zero is the first observation. An early poll leaves the
            % next sample due at the same time, even across many short polls.
            if isempty(obj.prSampleOrigin)
                obj.prSampleOrigin = pollTime;
            end
            first = obj.prNextSample;
            if obj.prSampleOrigin + first / rate > pollTime
                gaze = [];
                return
            end

            % Calculate from the origin to avoid accumulating rounding error
            % in POSIX timestamps. Check the next boundary directly in case
            % subtraction rounded a whole interval down.
            last = floor((pollTime - obj.prSampleOrigin) * rate);
            if obj.prSampleOrigin + (last + 1) / rate <= pollTime
                last = last + 1;
            end
            time = obj.prSampleOrigin + (first:last)' / rate;

            % The mouse reports only its current position. As before, use
            % that position for every sample due after a gap in polling.
            rect = obj.MouseWindowRes;
            xy = repmat([mx / rect(3), my / rect(4)], numel(time), 1);
            gaze = teConvertGaze(xy, time, 'xyt', 'taskengine2');
            gaze = obj.StoreNewGaze(gaze);
            obj.prBufferLastUpdate = time(end);
            obj.prNextSample = last + 1;
        end

        function BeginCalibration(~)
            teEcho('Calibration skipped when using mouse as eye tracker.\n');
        end
        
        function success = ComputeCalibration(~)
            success = true;
            teEcho('Calibration skipped when using mouse as eye tracker.\n');
        end
        
        % get / set
        function val = get.MouseWindowPtr(obj)
            val = obj.prMouseWindowPtr;
        end
        
        function set.MouseWindowPtr(obj, val)
            obj.prMouseWindowPtr = val;
        end
        
        function val = get.MouseWindowRes(obj)
            if isempty(obj.prMouseWindowPtr)
                val = [];
            else
                val = Screen('Rect', obj.prMouseWindowPtr);
            end
        end
        
    end
    
end