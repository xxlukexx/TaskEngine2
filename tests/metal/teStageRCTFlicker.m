function staged = teStageRCTFlicker(originalFile,folder)
% Adapt a private copy of the packaged RCT1 trial. Keep its setup,
% definitions and output fields identical for the two timing paths.
    % Only replace the known animation loop. Reject a changed study file.
    [ok, checksum] = system(sprintf('shasum -a 256 "%s"',originalFile));
    assert(ok == 0 && startsWith(checksum, ...
        '3b243d1c54728be9a000f29cb012426cca53180a77482504126bfed004b750c1'))
    original = fileread(originalFile);
    first = strfind(original, '    onset               = inf;');
    last = strfind(original, '    % record mean and standard deviation');
    assert(isscalar(first) && isscalar(last) && first < last)
    replacement = sprintf(['    revDur = 1 / freq;\n' ...
        '    [onset, offset, revTimes] = teMetalFlicker( ...\n' ...
        '        pres, stim, rect, vars.freq, duration, eventName);\n\n']);
    staged = fullfile(folder,'vis_ss_trial.m');
    assert(~isfile(staged))
    fid = fopen(staged,'w');
    fprintf(fid,'%s',[original(1:first-1) replacement original(last:end)]);
    fclose(fid);

end
