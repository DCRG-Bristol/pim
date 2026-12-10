function isOk = unzipFromUrl(package, url)
% download the zip at url and unzip it into package.installDir
    isOk = true;

    zipFileName = [tempname '.zip'];
    cleanup = onCleanup(@() deleteIfExists(zipFileName));
    try
        zipFileName = websave(zipFileName, url);
    catch ME
        warning('pim:downloadFailed', 'Could not download ''%s'': %s', url, ME.message);
        isOk = false; return;
    end
    try
        unzip(zipFileName, package.installDir);
    catch
        isOk = false; return;
    end

    folderNames = dir(package.installDir);
    numFolderNames = numel(folderNames);
    ndirs = sum([folderNames.isdir]);
    if ...
        ((numFolderNames == 3) && (ndirs == 3)) ...
        || ((numFolderNames == 4) && (ndirs == 3) ...
        && strcmpi(folderNames(~[folderNames.isdir]).name, 'license.txt'))
        % only folders are '.', '..', and package folder (call it dirName)
        %       and then maybe a license file,
        %       so copy the subtree of dirName and place inside installDir
        folderNames = folderNames([folderNames.isdir]);
        fldr = folderNames(end).name;
        dirName = fullfile(package.installDir, fldr);
        try
            movefile(fullfile(dirName, '*'), package.installDir);
        catch % hack for handling packages like cbrewer 34087
            movefile(fullfile(dirName, package.name, '*'), package.installDir);
        end
        rmdir(dirName, 's');
    end
end

function deleteIfExists(file)
if isfile(file)
    delete(file);
end
end
