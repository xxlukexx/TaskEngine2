function frames = metalSequence(folder, codes, imageCount, coverLaptop, waitForCamera)
% Present one experimental sequence on the external monitor and collect
% the GPU's display times without blocking MATLAB on each frame.
% Use a new folder. Image codes -1, -2, ... refer to img01.png, img02.png, ...
% Positive codes up to 8191 are optical counters. 8192 is a dark blank.

    if nargin < 5, waitForCamera = false; end
    if nargin < 4, coverLaptop = true; end
    if nargin < 3, imageCount = 0; end
    if ~isfolder(folder), mkdir(folder); end

    count = numel(codes);
    teMetal('open', folder, count, imageCount, double(coverLaptop))
    cleanup = onCleanup(@() teMetal('close'));

    % The host holds the guard pattern until the first submission.
    if waitForCamera
        deadline = tic;
        while ~isfile(fullfile(folder, 'go'))
            assert(toc(deadline)<85, 'No camera start signal.')
            pause(.02)
        end
    end

    % Queue the whole trial so the GPU never has to wait for MATLAB.
    % Each poll returns new records, in submission order.
    allRows = nan(count, 8);
    received = 0;
    teMetal('submit', codes)
    deadline = tic;
    state = 2;
    while state ~= 3
        [rows, state] = teMetal('poll');
        n = size(rows, 1);
        allRows(received+(1:n), :) = rows;
        received = received+n;
        assert(toc(deadline) < 5+count*.03, 'No end of sequence.')
        if state ~= 3, pause(.05); end
    end
    assert(received == count && isequal(allRows(:, 1), (1:count)'))
    assert(isequal(allRows(:, 2), codes(:)))

    % All timestamps are in host seconds. No correction for stimulus
    % latency is applied. A missing callback or zero time is invalid.
    frames = array2table(allRows, 'VariableNames', {'Sequence','Code', ...
        'Start','Acquired','Commit','Presented','Notified','Callback'});
    frames.Valid = frames.Callback == 1 & frames.Presented > 0;
    frames.IntervalMs = [nan; diff(frames.Presented)*1000];
    frames.IntervalMs(~frames.Valid | [false; ~frames.Valid(1:end-1)]) = nan;
    save(fullfile(folder,'metal.mat'), 'frames','coverLaptop','imageCount')
    fprintf('%d rows, %d invalid, %d intervals over 15 ms, %d nonpositive.\n', ...
        count, nnz(~frames.Valid), nnz(frames.IntervalMs>15), nnz(frames.IntervalMs<=0))
end
