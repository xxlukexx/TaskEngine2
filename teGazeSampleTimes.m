function [time, origin, last] = teGazeSampleTimes(origin, first, rate, pollTime)
% Find the samples due from a mouse or keyboard in TE seconds.
% The first observation is sample zero. Use an integer index throughout
% so short polls do not lose time and rounding errors do not accumulate.

    if isempty(origin)
        origin = pollTime;
    end
    if origin + first / rate > pollTime
        time = [];
        last = first - 1;
        return
    end

    % Check the next boundary directly in case subtracting POSIX times
    % rounded a whole interval down.
    last = floor((pollTime - origin) * rate);
    if origin + (last + 1) / rate <= pollTime
        last = last + 1;
    end
    time = origin + (first:last)' / rate;
end
