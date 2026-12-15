function [sequence, edges] = teFlickerSequence(blank, visible, patched, hz, duration, refreshHz, patchSeconds)
% Round each reversal from the trial origin to avoid cumulative phase drift.
% Each epoch starts at one intended reversal. The last frame is a blank.
    validateattributes(hz,{'numeric'},{'real','scalar','finite','positive'})
    validateattributes(refreshHz,{'numeric'},{'real','scalar','finite','positive'})
    validateattributes(duration,{'numeric'},{'real','scalar','finite','positive'})
    validateattributes(patchSeconds,{'numeric'},{'real','scalar','finite','nonnegative'})
    cycles = hz*duration;
    assert(abs(cycles-round(cycles))<1e-8 && round(cycles)>=1, ...
        'teSequence:Cycles','Choose a whole number of cycles.')
    assert(2*hz<=refreshHz && duration*refreshHz<=99999,'Unsupported frequency or length.')
    edges = 1+round((0:2*round(cycles))*refreshHz/(2*hz));
    frames = repmat(blank,1,edges(end));
    patchFrames = round(patchSeconds*refreshHz);
    assert(patchFrames<=min(diff(edges)), 'teSequence:Patch','Patch would outlast a half cycle.')
    for k = 1:2:numel(edges)-1
        frames(edges(k):edges(k+1)-1) = visible;
        frames(edges(k):edges(k)+patchFrames-1) = patched;
    end
    sequence = teSequence(frames,'phase',edges);
end
