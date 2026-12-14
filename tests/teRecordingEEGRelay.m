classdef teRecordingEEGRelay < teEventRelay
% Record marker requests and confirm simulated writes without opening a port.
    properties
        LastSuccessfulSend = NaN
        LastReset = struct([])
        Codes = []
        Confirm = true
    end
    methods
        function when = SendEvent(obj, event, ~, ~)
            when = NaN;
            if ~isnumeric(event), return, end
            obj.Codes(end+1) = event;
            if obj.Confirm
                when = GetSecs;
                obj.LastSuccessfulSend = when;
                obj.LastReset = struct('complete_s', GetSecs);
            end
        end
    end
end
