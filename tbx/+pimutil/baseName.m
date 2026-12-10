function name = baseName(name)
% A package name without any owner prefix: dcrg-bristol/baff -> baff
    name = regexprep(string(name), '^.*[/\\]', '');
end
