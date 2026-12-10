classdef PimPackage < handle
    %PIMPACKAGE A package installed (or about to be installed) by pim

    properties
        name string = "";           % what pim calls it (what you type to uninstall it)
        declaredName string = ""    % what its own version.txt calls it, if it says
        version string = ""         % line 1 of its version.txt, if it has one
        nameIsGuess logical = false % name was guessed from the url; version.txt may still change it on install
        url string = ""             % where it came from (a path for local installs)
        searched logical = false    % url was found by searching GitHub, not given with -u
        internalDir string = "";
        releaseTag string = ""
        addPath logical = true;
        localInstall logical = false
        noRmdirOnUninstall logical = false
        addAllDirsToPath logical = false
        collection string = "default"
        installDir string = ""
        mdir string = ""
        downloadDate

        query string = ""
    end

    methods
        % quotes are stripped so paths from requirements files can be quoted
        function set.url(obj,val)
            obj.url = strrep(string(val),'"','');
        end
        function set.internalDir(obj,val)
            obj.internalDir = strrep(string(val),'"','');
        end
        function set.installDir(obj,val)
            obj.installDir = strrep(string(val),'"','');
        end
        function set.mdir(obj,val)
            obj.mdir = strrep(string(val),'"','');
        end

    end

    methods
        function s = toStruct(pkg)
            % plain struct of all properties, for storing in MATLAB prefs
            % (storing the object itself breaks if this class ever changes)
            for name = string(properties(pkg))'
                s.(name) = pkg.(name);
            end
        end

        function inPlace = isInPlace(pkg)
            % true if pim uses the user's own folder (installed with --local -e)
            inPlace = pkg.localInstall && pkg.noRmdirOnUninstall;
        end

        function refreshPathFolders(pkg)
            % A folder used in place is the user's own, so its pathlist.txt
            % (or folder layout) and the name in its version.txt can change
            % after install. Work them out again, in memory only. Packages pim copied are left as
            % installed; update or reinstall them to pick up changes.
            if ~isfolder(pkg.installDir)
                return;
            end
            if pkg.isInPlace()
                info = pimutil.readVersionFile(pkg.installDir);
                pkg.mdir = findMDirOfPackage(pkg);
                pkg.declaredName = info.name;
                pkg.version = info.version;
            elseif pkg.version == ""
                % installed by an older pim, which didn't keep the version
                pkg.version = pimutil.readVersionFile(pkg.installDir).version;
            end
        end

        function line = toRequirementsLine(pkg, defaultInstallDir)
            % one line of a requirements file (pim install -i) that installs
            % this package again; defaultInstallDir is left out of the line
            inPlace = pkg.isInPlace();
            parts = pkg.name;
            if inPlace
                parts(end+1) = "-u " + quoteIfNeeded(pkg.installDir) + " --local -e";
            elseif pkg.localInstall
                parts(end+1) = "-u " + quoteIfNeeded(pkg.url) + " --local";
            elseif pkg.url ~= ""
                parts(end+1) = "-u " + quoteIfNeeded(pkg.url);
            end
            if ~pkg.localInstall && pkg.releaseTag ~= ""
                parts(end+1) = "-t " + pkg.releaseTag;
            end
            if pkg.internalDir ~= ""
                parts(end+1) = "-n " + quoteIfNeeded(pkg.internalDir);
            end
            if pkg.addAllDirsToPath
                parts(end+1) = "--all-paths";
            end
            if ~pkg.addPath
                parts(end+1) = "--no-paths";
            end
            if ~inPlace && ~strcmpi(fileparts(pkg.installDir), defaultInstallDir)
                parts(end+1) = "-d " + quoteIfNeeded(string(fileparts(pkg.installDir)));
            end
            line = strjoin(parts, " ");
        end
    end

    methods (Static)
        function pkg = fromStruct(s)
            % rebuild a PimPackage from a struct made by toStruct; fields
            % that are no longer properties are ignored
            pkg = PimPackage();
            for name = string(fieldnames(s))'
                if isprop(pkg, name)
                    pkg.(name) = s.(name);
                end
            end
        end
    end

    methods
        function remove(pkg,opts)
            % take the package off the path and delete it (the caller has
            % already listed it and asked for confirmation)
            arguments
                pkg PimPackage
                opts PimOpts
            end

            pkg.UpdatePath(false,isRemove=true);

            % check for uninstall file
            checkForFileAndRun(pkg.installDir, 'uninstall.m', opts);

            if isfolder(pkg.installDir)
                if ~pkg.noRmdirOnUninstall
                    rmdir(pkg.installDir, 's');
                else
                    fprintf('Not removing directory because it was pre-existing before install: ''%s''\n', pkg.installDir);
                end
            end
        end

        function success = UpdatePath(pkg,dryRun,fopts)
            arguments
                pkg
                dryRun = false;
                fopts.isRemove = false;
            end
            success = false;
            if ~pkg.addPath
                return;
            end
            for i = 1:length(pkg.mdir)
                dirPath = fullfile(pkg.installDir, pkg.mdir(i));
                if isfolder(dirPath)
                    success = true;
                    if fopts.isRemove
                        verb = 'Removing path';
                        dryVerb = 'Would remove from path';
                        action = @(d) rmpath(d);
                    else
                        verb = 'Adding to path';
                        dryVerb = 'Would add to path';
                        action = @(d) addpath(d);
                    end
                    if dryRun
                        fprintf('%s: ''%s''\n', dryVerb, dirPath);
                        continue;
                    end
                    fprintf('%s: ''%s''\n', verb, dirPath);
                    if pkg.addAllDirsToPath
                        fprintf('...and all its sub-folders (--all-paths).\n');
                        action(genpath(dirPath)); % includes dirPath itself
                    else
                        action(dirPath);
                    end
                else
                    warning('Path to package does not exist: %s', dirPath);
                end
            end
        end

        function isOk = install(pkg,opts)
            % Install the package by downloading url, unzipping, and finding paths to add.
            %
            % The files are fetched into a staging folder first. Only when that
            % has worked is the name settled (a name the user left out comes from
            % version.txt) and the staging folder moved to its place, so a failed
            % download or update never touches the previous copy.
            arguments
                pkg PimPackage
                opts PimOpts
            end
            isOk = false;
            replace = opts.force || opts.replace;
            inPlace = opts.localInstall && opts.localInstallUseLocal;
            target = pkg.installDir; % where it will live (an in-place install lives in the user's folder)

            % a typed name is known already, so a clash is reported before downloading
            if ~pkg.nameIsGuess && isfolder(target) && ~replace
                warning('pim:folderExists', ['Could not install because folder already exists. ' ...
                    'Try adding ''--force'' to overwrite.']);
                return;
            end

            if inPlace
                % nothing is copied: the folder is only checked and then used where it is
                if ~fetchPackage(pkg, opts)
                    warning('pim:installFailed', 'Could not install ''%s''.', pkg.name);
                    return;
                end
                if isfolder(target)
                    rmdir(target, 's'); % an earlier copy made by pim
                end
            else
                parent = string(fileparts(target));
                if ~isfolder(parent)
                    mkdir(parent);
                end
                staging = fullfile(parent, sprintf('.pim-staging-%d', randi(1e9)));
                cleanup = onCleanup(@() removeFolder(staging)); %#ok<NASGU>

                pkg.installDir = staging;
                try
                    fetched = fetchPackage(pkg, opts);
                catch err
                    pkg.installDir = target;
                    rethrow(err);
                end
                if ~fetched
                    pkg.installDir = target;
                    warning('pim:installFailed', 'Could not install ''%s''.', pkg.name);
                    return;
                end

                if pkg.nameIsGuess
                    % no name was given: the package's own version.txt gets the
                    % say, and the name guessed from the url is the fallback
                    pkg.nameIsGuess = false;
                    declared = pimutil.readVersionFile(staging).name;
                    if declared ~= ""
                        fprintf('Using the name ''%s'' from version.txt.\n', declared);
                        pkg.name = declared;
                        pkg.query = declared;
                        target = fullfile(parent, declared);
                    else
                        fprintf(['No name in version.txt: using ''%s'' from the url. If other packages need ' ...
                            'it under another name, put that name on line 2 of version.txt.\n'], pkg.name);
                    end
                end
                pkg.installDir = target;

                backup = "";
                if isfolder(target)
                    if ~replace
                        warning('pim:folderExists', ['Could not install ''%s'': the folder ''%s'' already exists. ' ...
                            'Try adding ''--force'' to overwrite, or use ''pim update''.'], pkg.name, target);
                        return;
                    end
                    fprintf('Moving previous version aside.\n');
                    backup = target + "_pim_old";
                    removeFolder(backup);
                    movefile(target, backup);
                end
                try
                    if ~isfolder(fileparts(target))
                        mkdir(fileparts(target));
                    end
                    movefile(staging, target);
                catch err
                    if backup ~= "" && isfolder(backup)
                        movefile(backup, target);
                        fprintf('Restored the previous version.\n');
                    end
                    rethrow(err);
                end
                removeFolder(backup);
            end

            isOk = true;
            pkg.downloadDate = datetime('now');
            pkg.mdir = findMDirOfPackage(pkg);
            info = pimutil.readVersionFile(pkg.installDir);
            pkg.declaredName = info.name;
            pkg.version = info.version;

            % check for install.m and run after confirming
            checkForFileAndRun(pkg.installDir, 'install.m', opts);
        end


    end
end

function removeFolder(folder)
% delete a folder and everything in it, if it exists
if folder ~= "" && isfolder(folder)
    try
        rmdir(folder, 's');
    catch
        warning('pim:cannotDelete', 'Could not delete ''%s''. You can delete it yourself.', folder);
    end
end
end

function s = quoteIfNeeded(s)
% quote a value for a requirements file if it contains spaces
s = string(s);
if ~isempty(regexp(s, '\s', 'once'))
    s = """" + s + """";
end
end
