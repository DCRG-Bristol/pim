function ok = isVersion(v)
% A version is dotted numbers, like 1.2 or 0.1.0.8
    ok = isscalar(string(v)) && ~isempty(regexp(string(v), '^\d+(\.\d+)*$', 'once'));
end
