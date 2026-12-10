function dispTree(name)
% print the sub-directories of a folder as a simple tree
    d = dir(name);
    folderNames = {d([d.isdir]).name};
    folderNames = folderNames(~ismember(folderNames, {'.', '..'}));
    for i = 1:numel(folderNames)
        if i == numel(folderNames)
            branch = char(9492);
        else
            branch = char(9500);
        end
        disp([branch char(9472) char(9472) char(9472) folderNames{i}])
    end
end
