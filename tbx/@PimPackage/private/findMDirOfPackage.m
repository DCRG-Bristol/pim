function mdir = findMDirOfPackage(package)
% find mdir (folder containing .m files that we will add to path)
mdir = "";
    if ~package.addPath
        return;
    end
    if ~(package.internalDir == "")
        if isfolder(fullfile(package.installDir, package.internalDir))
        mdir = string(package.internalDir);
            return;
        else
            warning('Ignoring internal-dir because it did not exist in package. Valid options are:');
            dispTree(package.installDir);
        end
    end
% check if pathlist file exist if so use this to define mdirs
pathfile = fullfile(package.installDir, 'pathlist.txt');
if ~isfile(pathfile) % older packages used camel case
    pathfile = fullfile(package.installDir, 'pathList.txt');
end
if isfile(pathfile)
    local_paths = readlines(pathfile);
    local_paths = local_paths(strlength(strtrim(local_paths)) > 0);
    mdir = local_paths(isfolder(fullfile(package.installDir, local_paths)));
    return
end
	folderNames = dir(fullfile(package.installDir, '*.m'));
    if ~isempty(folderNames)
    % all is well; *.m files exist in base directory
        return;
    else
    M_DIR_ORDER = {'bin', 'src', 'lib', 'code','tbx'};
        for ii = 1:numel(M_DIR_ORDER)
            folderNames = dir(fullfile(package.installDir, M_DIR_ORDER{ii}, '*.m'));
            if ~isempty(folderNames)
            mdir = string(M_DIR_ORDER{ii});
                return;
            end
        end
    end
    warning('Could not find a folder with .m files. No folders were added to the path.');
    fprintf('You can specify which folder to add to the path by installing again with -n:\n   >> pim install %s -n [foldername] --force\nThe following are internal folder names that you can add with this option:\n', package.name);
    dispTree(package.installDir);
end

