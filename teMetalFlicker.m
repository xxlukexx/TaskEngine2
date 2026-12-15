function [onset, offset, revTimes] = teMetalFlicker(pres, stim, rect, hz, duration, eventName)
% Queue a static visual steady-state stimulus. Keep the original reversal
% count and trial fields. Confirm each visible transition before logging it.
    assert(pres.MetalActive && ~stim.isMovie)
    pres.DrawBackColour
    blank = pres.CaptureFrame(false);
    pres.DrawStim(stim,rect)
    visible = pres.CaptureFrame(false);
    patched = visible;
    if pres.LightPatchEnabled
        pres.DrawStim(stim,rect)
        patched = pres.CaptureFrame(true);
    end

    [sequence,edges] = teFlickerSequence(blank,visible,patched,hz,duration,100,pres.LightPatchAutoOff);
    for k = 1:2:numel(edges)-1
        sequence.SendRegisteredEvent(edges(k),'FLICKER_ONSET')
        sequence.SendRegisteredEvent(edges(k+1),'FLICKER_OFFSET')
    end
    sequence.SendRegisteredEvent(edges(end),'ICON_OFFSET')
    pres.SendRegisteredEvent(eventName,'on_next_refresh');
    [onset,offset,times,slots] = pres.PlaySequence(sequence);

    % A late flip can shorten an exposure. Never invent a lost reversal.
    actual = min(slots,numel(sequence.Frames));
    first = [true; diff(reshape(sequence.Epoch(actual),[],1))~=0];
    assert(isequal(reshape(sequence.Epoch(actual(first)),1,[]),edges))
    revTimes = times(first);
    revTimes(end) = [];
    assert(all(sequence.Frames(actual(first)) == sequence.Frames(edges)), ...
        'A flicker transition lost its sensor patch.')
end
