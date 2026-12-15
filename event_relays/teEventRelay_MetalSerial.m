classdef teEventRelay_MetalSerial < teEventRelay
% Opt-in serial output owned by the live Metal session. Register as 'eeg'
% after StartMetal. The native writer closes with that session. Write times
% are host times, not measurements of electrical edges at the amplifier.

    properties (SetAccess = private)
        EEGPort
        Protocol
        LastSuccessfulSend = NaN
    end

    methods
        function obj = teEventRelay_MetalSerial(port, protocol)
            switch protocol
                case 'Nijmegen'
                    baud = 115200;
                case 'Ghent'
                    baud = 9600;
                case 'RobBinary57600'
                    baud = 57600;
                otherwise
                    error('Choose Nijmegen, Ghent or RobBinary57600.')
            end
            obj.EEGPort = char(port);
            obj.Protocol = protocol;
            teMetal('serialOpen',obj.EEGPort,baud)
        end

        function when = SendEvent(obj, event, ~, ~)
        % Immediate events keep their existing meaning.
            when = NaN;
            if ~isnumeric(event), return, end
            validateattributes(event,{'numeric'},{'real','scalar','integer','>=',1,'<=',255})
            when = teMetal('serialWrite',double(event));
            obj.LastSuccessfulSend = when;
        end

        function RecordWrite(obj, when)
            obj.LastSuccessfulSend = when;
        end
    end
end
