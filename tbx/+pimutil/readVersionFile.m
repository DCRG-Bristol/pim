function info = readVersionFile(folder)
% Read <folder>/version.txt. Its format is
%
%   0.1.0.8      <- line 1: the version (digits and dots)
%   baff         <- line 2 (optional): the package's name
%
% INFO.version and INFO.name are "" when missing. A file that doesn't have
% exactly this shape gives no name (pim never guesses); only line 1 is needed
% for a version, so readers that take just the first line keep working.
    info = struct('version', "", 'name', "");
    file = fullfile(folder, 'version.txt');
    if ~isfile(file)
        return;
    end
    try
        txt = fileread(file, 'Encoding', 'UTF-8');
    catch
        return;
    end
    txt = erase(string(txt), char(65279)); % byte order mark
    lines = strtrim(splitlines(txt));
    while ~isempty(lines) && lines(end) == "" % trailing blank lines
        lines(end) = [];
    end
    if isempty(lines) || isempty(regexp(lines(1), '^\d+(\.\d+)*$', 'once'))
        return;
    end
    info.version = lines(1);
    if numel(lines) == 2 && pimutil.isValidName(lines(2))
        info.name = lines(2);
    end
end
