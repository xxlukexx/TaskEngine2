classdef teEventRelay_RobBinary57600 < teEventRelay
    % GEN2020 EEG adaptor: individual raw bytes at 57600 baud, 8N1.
    % SendEvent holds the code for 1 ms and writes zero before returning.
    % A 1 ms low interval is enforced before the next code, only if needed.
    % The returned time is the code write completion,
    % not the reset time or a measured physical TTL onset.
    properties (SetAccess = private)
        EEGPort
        % Monotonic completion time of the last fully successful event/reset pair.
        LastSuccessfulSend = NaN
        LastWrite = struct([])
        LastReset = struct([])
    end
    properties (Access = private)
        ptr = []
        faulted = false
    end
    methods
        function obj = teEventRelay_RobBinary57600(port)
            obj.EEGPort = port;
            obj.ptr = IOPort('OpenSerialPort', port, ...
                'BaudRate=57600 DataBits=8 StopBits=1 Parity=None FlowControl=None');
            try
                obj.writeByte(0);
                WaitSecs(.001);
            catch err
                delete(obj);
                failure = MException('RobTTL:WriteFailed', 'EEG write failed. %s', err.message);
                throw(addCause(failure, err))
            end
        end
        function delete(obj)
            if ~isempty(obj.ptr)
                ptr = obj.ptr;
                obj.ptr = [];
                IOPort('Close', ptr);
            end
        end
        function when = SendEvent(obj, event, varargin)
            % Broadcast text and cell messages belong to the log relay.
            if ischar(event) || isstring(event) || iscell(event)
                when = NaN;
                return
            end
            validateattributes(event, {'numeric'}, ...
                {'real', 'finite', 'scalar', 'integer', '>=', 1, '<=', 255});
            if obj.faulted
                error('RobTTL:Faulted', 'Previous write failed; stop and check the device.');
            end
            % Enforce the low interval at the next event, not after every reset.
            WaitSecs('UntilTime', obj.LastReset.complete_s + .001);
            entry = obj.writeByte(event);
            when = entry.complete_s;
            % Separate writes and dwell times are essential: a multi-byte
            % write can expose only its final value at the TTL output.
            WaitSecs(.001);
            obj.writeByte(0);
            obj.LastSuccessfulSend = when;
        end
    end
    methods (Access = private)
        function entry = writeByte(obj, event)
            entry = struct('event', double(event), 'bytes', double(uint8(event)), ...
                'host_before_s', GetSecs, 'count', 0, 'complete_s', NaN, 'error', '');
            try
                [entry.count, entry.complete_s, entry.error] = ...
                    IOPort('Write', obj.ptr, uint8(event));
            catch err
                obj.faulted = true;
                entry.error = err.message;
                obj.storeWrite(entry);
                failure = MException('RobTTL:WriteFailed', 'EEG write failed. %s', err.message);
                throw(addCause(failure, err))
            end
            obj.storeWrite(entry);
            if entry.count ~= 1 || ~isempty(entry.error)
                obj.faulted = true;
                error('RobTTL:WriteFailed', 'Write returned %d/1 bytes: %s', entry.count, entry.error);
            end
        end
        function storeWrite(obj, entry)
            if entry.event == 0
                obj.LastReset = entry;
            else
                obj.LastWrite = entry;
            end
        end
    end
end
