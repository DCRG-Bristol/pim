function ok = isValidName(name)
% A package name is one word: a letter, then letters, digits, _ - or .
% (so it is safe as a folder name and as the first word of a requirements line).
    ok = isscalar(string(name)) && ~isempty(regexp(string(name), '^[A-Za-z][A-Za-z0-9_.-]*$', 'once'));
end
