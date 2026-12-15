function source = teSourceVersion(folder, names)
% Fingerprint the actual source files, including uncommitted and staged copies.
% Compare digests within a build. Even a change in line endings changes the hash.
    if nargin < 2
        files = dir(fullfile(folder, '*.m'));
        names = {files.name};
    end
    source.folder = folder;
    source.files = sort(names(:));
    source.sha256 = cell(size(source.files));
    for k = 1:numel(source.files)
        file = fullfile(folder, source.files{k});
        fid = fopen(file, 'rb');
        assert(fid >= 0, 'Cannot read source file %s.', file)
        closeFile = onCleanup(@() fclose(fid));
        info = dir(file);
        bytes = fread(fid, inf, '*int8');
        assert(numel(bytes) == info.bytes, 'Incomplete read of %s.', file)
        clear closeFile
        hash = java.security.MessageDigest.getInstance('SHA-256');
        if ~isempty(bytes), hash.update(bytes); end
        value = typecast(hash.digest(), 'uint8');
        source.sha256{k} = lower(reshape(dec2hex(value, 2)', 1, []));
    end
end
