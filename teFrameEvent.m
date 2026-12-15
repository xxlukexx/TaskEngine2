function item = teFrameEvent(event, type, registered)
% Retain the payload until the participant frame has a presentation time.
    if isstring(type) && isscalar(type), type = char(type); end
    if registered && isstring(event) && isscalar(event), event = char(event); end
    assert(~isempty(event) && (~registered || ischar(event)), ...
        'An event is required. Registered events need a name.')
    assert(isempty(type) || (ischar(type) && isrow(type)), 'Expected a relay name.')
    item.event = event;
    item.type = type;
    item.registered = registered;
end
