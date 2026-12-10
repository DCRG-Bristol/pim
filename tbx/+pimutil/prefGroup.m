function group = prefGroup()
% Name of the MATLAB preference group pim keeps its metadata in.
% Defaults to 'pim'; set the PIM_PREF_GROUP environment variable to use a
% different one (the tests do this so they never touch your real packages).
    group = getenv('PIM_PREF_GROUP');
    if isempty(group)
        group = 'pim';
    end
end
