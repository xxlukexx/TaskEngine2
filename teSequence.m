classdef teSequence < handle
% Describe a trial as indices returned by pres.CaptureFrame, one per refresh.
% 'ordered' shows every entry. 'phase' can skip slots to recover the
% intended rhythm. Optional boundaries mark the first slot of each epoch.
% An epoch event belongs to its first confirmed image, once per epoch.

    properties (SetAccess = private)
        Frames
        PhaseLocked
        Epoch
        Events
    end

    methods
        function obj = teSequence(frames, mode, starts)
            if nargin < 2, mode = 'ordered'; end
            validateattributes(frames,{'numeric'},{'vector','nonempty','real', ...
                'finite','positive','integer','<=',8,'nonsparse'})
            mode = validatestring(mode,{'ordered','phase'});
            obj.Frames = double(frames(:)');
            obj.PhaseLocked = strcmp(mode,'phase');
            n = numel(frames);
            if nargin < 3, starts = 1:n; end
            validateattributes(starts,{'numeric'},{'vector','nonempty','real', ...
                'integer','positive','increasing','<=',n})
            assert(starts(1)==1,'The first epoch must start on slot 1.')
            starts = double(starts(:)');
            obj.Epoch = repelem(starts,diff([starts n+1]));
            obj.Events = cell(1,n);
        end

        function SendEvent(obj, slot, event, type)
        % Attach a raw event, optionally addressed to a single relay.
            if nargin < 4, type = []; end
            obj.append(slot,event,type,false)
        end

        function SendRegisteredEvent(obj, slot, key)
        % Resolve the registered event against the presenter at playback.
            obj.append(slot,key,[],true)
        end
    end

    methods (Access = private)
        function append(obj, slot, event, type, registered)
            validateattributes(slot,{'numeric'},{'scalar','real','integer', ...
                'positive','<=',numel(obj.Frames)})
            assert(obj.Epoch(slot)==slot,'teSequence:Epoch','Attach the event to the start of its epoch.')
            item = teFrameEvent(event,type,registered);
            obj.Events{slot}{end+1} = item;
        end
    end
end
