function c = compareVersions(a, b)
% Compare two dotted version numbers: -1 if a is older than b, 0 if they are
% the same, 1 if a is newer. Missing parts count as 0 (1.2 equals 1.2.0.0) and
% parts compare as numbers (1.10 is newer than 1.9). NaN if either isn't a version.
    a = string(a);
    b = string(b);
    if ~pimutil.isVersion(a) || ~pimutil.isVersion(b)
        c = NaN;
        return;
    end
    pa = double(split(a, "."));
    pb = double(split(b, "."));
    n = max(numel(pa), numel(pb));
    pa(end+1:n) = 0;
    pb(end+1:n) = 0;
    d = find(pa ~= pb, 1);
    if isempty(d)
        c = 0;
    else
        c = sign(pa(d) - pb(d));
    end
end
