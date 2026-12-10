function deps = readDependencies(folder)
% Read the packages a package needs, from <folder>/requirements.txt.
%
% The file is written like a pim requirements file, one package per line:
%
%   baff                                   % any installed copy will do
%   baff>=0.1.0                            % ...as long as it is at least this version
%   baff>=0.1.0 -u https://github.com/owner/baff.git -t v0.1.2
%   owner/baff>=0.1.0                      % shorthand for the GitHub repository owner/baff
%
% Lines starting with % or # are comments. The -u, -t, -n, -q, --all-paths and
% --no-paths options are used when the package has to be installed; options
% that would change how or where pim installs (--copy, -d, -c, --force, ...)
% are not allowed in a file that is shipped with a package.
%
% DEPS is a struct array with fields name, minVersion, tag, args (options for
% 'pim install') and line (the text). A line that can't be read is skipped,
% with a single warning.
    deps = struct('name', {}, 'minVersion', {}, 'tag', {}, 'args', {}, 'line', {});
    file = fullfile(folder, 'requirements.txt');
    if ~isfile(file)
        return;
    end
    try
        txt = fileread(file, 'Encoding', 'UTF-8');
    catch
        return;
    end
    lines = splitlines(erase(string(txt), char(65279))); % byte order mark

    notAllowed = ["--local" "-e" "--use-local" "--copy" "-i" "--infile" "infile" "-d" "--install-dir" "install-dir" ...
        "-c" "--collection" "collection" "--force" "-f" "--approve" "--dry-run" "--debug" "-o" "--outfile" "outfile"];
    urlOptions = ["-u" "url" "--url"];
    tagOptions = ["-t" "release-tag" "--release-tag"];

    bad = strings(0);
    for ii = 1:numel(lines)
        line = strtrim(lines(ii));
        if line == "" || startsWith(line, ["%" "#"])
            continue;
        end
        line = regexprep(line, '^(\S+?)\s*>=\s*(\d)', '$1>=$2'); % allow "baff >= 0.1"
        tokens = string(regexp(line, '"[^"]*"|\S+', 'match'));
        % the first word is  [owner/]name  or  [owner/]name>=version
        parts = split(tokens(1), ">=");
        minVersion = "";
        ok = numel(parts) <= 2;
        if numel(parts) == 2
            minVersion = parts(2);
            ok = pimutil.isVersion(minVersion);
        end
        t = regexp(parts(1), '^(?<owner>[\w.\-]+/)?(?<name>[A-Za-z][\w.\-]*)$', 'names', 'once');
        args = tokens(2:end);
        if ~ok || isempty(t) || any(ismember(lower(args), notAllowed))
            bad(end+1) = sprintf('line %d ''%s''', ii, line); %#ok<AGROW>
            continue;
        end
        owner = "";
        if isfield(t, 'owner') % (a part of the name that is not there is left out of t)
            owner = string(t.owner);
        end
        if owner ~= "" && ~any(ismember(lower(args), urlOptions))
            args = ["-u" "https://github.com/" + owner + t.name + ".git" args];
        end
        tag = "";
        ix = find(ismember(lower(args), tagOptions), 1);
        if ~isempty(ix) && ix < numel(args)
            tag = args(ix + 1);
        end
        deps(end+1) = struct('name', string(t.name), 'minVersion', minVersion, ...
            'tag', tag, 'args', {cellstr(args)}, 'line', line); %#ok<AGROW>
    end
    if ~isempty(bad)
        warning('pim:badRequirements', ['Ignoring %d line(s) of ''%s'' that are not package requirements ' ...
            '(first: %s). See ''help pim'' for the format.'], numel(bad), file, bad(1));
    end
end
