function name = nameFromSource(source, isLocal)
% Best guess at a package name from where it comes from, for when none was
% given and version.txt doesn't name it:
%   local folder          its last folder name   C:\git\baff           -> baff
%   GitHub url            the repository name    github.com/o/baff.git -> baff
%   other url or git path its last part, without .git / .zip
% Returns "" if that isn't a valid name (see pimutil.isValidName).
    src = string(source);
    if isLocal
        leaf = regexp(regexprep(src, '[/\\]+$', ''), '[^/\\]+$', 'match', 'once');
    else
        src = regexprep(src, '[?#].*$', '');
        src = regexprep(src, '[/\\]+$', '');
        tok = regexp(src, 'api\.github\.com/repos/[^/]+/([^/]+)', 'tokens', 'once');
        if isempty(tok)
            tok = regexp(src, 'github\.com[/:][^/]+/([^/]+)', 'tokens', 'once');
        end
        if isempty(tok)
            tok = regexp(src, '([^/\\:]+)$', 'tokens', 'once');
        end
        leaf = "";
        if ~isempty(tok)
            leaf = string(tok{1});
        end
        leaf = regexprep(leaf, '(\.git|\.zip)$', '', 'ignorecase');
    end
    name = string(leaf);
    if isempty(name) || ismissing(name) || ~pimutil.isValidName(name)
        name = "";
    end
end
