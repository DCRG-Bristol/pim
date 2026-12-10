classdef PimPackage < handle
    %PACKAGEMETA Summary of this class goes here
    %   Detailed explanation goes here

    properties
        name string = "";
        url string = ""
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

        query string
    end

    methods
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
            arguments
                pkg PimPackage
                opts PimOpts
            end

            % delete package directories if they exist
            fprintf('Removing %s package(s) named ''%s''.\n', '1', pkg.name);
            if ~opts.force && ~pimutil.confirm()
                fprintf('Forget I asked.\n');
                return;
            end
            % remove from path
            pkg.UpdatePath(opts.debug,isRemove=true);

            % check for uninstall file
            checkForFileAndRun(pkg.installDir, 'uninstall.m', opts);

            if isfolder(pkg.installDir)
                % remove old directory
                if ~pkg.noRmdirOnUninstall
                    rmdir(pkg.installDir, 's');
                else
                    fprintf('Not removing directory because it was pre-existing before install: ''%s''\n', pkg.installDir);
                end
            end
        end

        function success = UpdatePath(pkg,debug,fopts)
            arguments
                pkg
                debug = false;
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
                    if ~debug
                        if  fopts.isRemove
                            fprintf('Removing path: %s\n', dirPath);
                            rmpath(dirPath);
                        else
                            fprintf('Adding to path: ''%s''\n', dirPath);
                            addpath(dirPath);
                        end
                    end

                    % add all folders to path
                    if pkg.addAllDirsToPath
                        fprintf('Adding paths to all sub-folders via --all-paths.\n');
                        if  fopts.isRemove
                            rmpath(genpath(dirPath));
                        else
                            addpath(genpath(dirPath));
                        end
                    end
                else
                    warning('Path to package does not exist: %s', dirPath);
                end
            end
        end

        function isOk = install(pkg,opts)
            arguments
                pkg PimPackage
                opts
            end
            % install package by downloading url, unzipping, and finding paths to add
            isOk = true;

            % check for previous package
            if isfolder(pkg.installDir) && ~opts.force
                warning('Could not install because folder already exists. Try adding ''--force'' to overwrite.');
                isOk = false;
                return;
            elseif isfolder(pkg.installDir)
                % remove old directory
                fprintf('Removing previous version from disk.\n');
                rmdir(pkg.installDir, 's');
            end

            isGitUrl = endsWith(pkg.url, '.git');
            if ~opts.localInstall && isGitUrl && ~contains(pkg.url, 'github.com')
                % install with git clone because not on github
                isOk = checkoutFromUrl(pkg);
                if ~isOk
                    warning('Error using ''git clone'' in Git CLI.');
                end
            elseif ~opts.localInstall
                % download zip (github .git urls are rewritten to a zipball url)
                pkg.url = handleCustomUrl(pkg.url, pkg.releaseTag);
                [isOk, pkg] = unzipFromUrl(pkg);
                if ~isOk
                    warning('Error downloading GitHub ZIP file.');
                end
            else % local install (using pre-existing local directory)
                % make sure path exists
                if ~isfolder(pkg.url)
                    warning('Provided path to local directory does not exist: ''%s''', pkg.url);
                    isOk = false; return;
                end

                % copy directory to installDir
                if ~opts.localInstallUseLocal
                    if ~isfolder(pkg.url)
                        warning('Could not find the ''%s'' directory. Try providing an absolute path.', pkg.url);
                        isOk = false; return;
                    end
                    mkdir(pkg.installDir);
                    isOk = copyfile(pkg.url, pkg.installDir);
                    if ~isOk
                        warning('Error copying directory.');
                    end
                else % no copy; just track the provided path
                    % make sure we have absolute path
                    [isDir, info] = fileattrib(pkg.url);
                    absPath = string(info.Name);
                    if ~isDir || ~isfolder(absPath)
                        warning('Could not find the ''%s'' directory. Try providing an absolute path.', absPath);
                        isOk = false; return;
                    else
                        pkg.installDir = absPath;
                    end
                end
            end
            if ~isOk
                warning('Could not install ''%s''.', pkg.name);
                return;
            end
            pkg.downloadDate = datetime('now');
            pkg.mdir = findMDirOfPackage(pkg);

            if isOk
                % check for install.m and run after confirming
                checkForFileAndRun(pkg.installDir, 'install.m', opts);
            end

        end


    end
end

