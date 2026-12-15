function [pressed,down,up] = master_look_queue(~)
% Replay one sustained Space hold in the habituation keyboard observer.
% The constructor checks its queue once, without requesting any outputs.
% Use that check as the origin, independent of window and sound startup.
    persistent trace
    if nargout==0
        seconds = [.5;2.5];
        role = ["default";"default"];
        key = ["space";"space"];
        down = [true;false];
        trace = teKeyboardReplay(table(seconds,role,key,down),GetSecs);
        return
    end
    [down,up] = trace.Poll('default',GetSecs);
    pressed = any(down);
end
