function same = sameName(a, b)
% True if two package names are the same package: names ignore case, and an
% owner prefix is not part of the name (dcrg-bristol/baff is baff).
    same = ~isempty(char(a)) && ~isempty(char(b)) && ...
        strcmpi(pimutil.baseName(a), pimutil.baseName(b));
end
