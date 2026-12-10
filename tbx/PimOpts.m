classdef PimOpts
    %PIMOPTS Options for a single call to pim (everything except the package itself)
    %   Create with PimOpts.Default() and fill in with Parse().

    properties
        action string                       % init, search, install, ...
        installDir string = ""              % where packages are installed
        installDirOverride logical = false  % true if the user passed -d
        collection string = ""
        inFile string = ""                  % requirements file to read (-i)
        outFile string = ""                 % file for 'pim freeze' to write (-o)
        force logical = false               % replace existing packages, auto-confirm prompts
        replace logical = false             % replace an existing package, but still ask before running its scripts (used by update)
        approve logical = false             % auto-confirm the requirements file list only
        dryRun logical = false              % report what would happen, change nothing
        noPaths logical = false             % don't add anything to the path
        addAllDirsToPath logical = false    % add all sub-folders of a package to the path
        copy logical = false                % --copy: copy a local folder instead of using it where it is
        localInstall logical = false        % url is a local folder (worked out from the url)
        localInstallUseLocal logical = false % ...and it is used where it is, not copied

        meta PimPackage                     % packages currently installed
    end

    methods
        function [pkg,opts] = Parse(opts,pkg,action,varargin)
        arguments
            opts PimOpts
            pkg PimPackage
            action string {mustBeMember(action,["init","search","install","uninstall","update","freeze","clear"])}
        end
        arguments (Repeating)
            varargin
        end
        opts.action = action;

        % some actions don't need a package name
        if isempty(varargin)
            switch opts.action
                case {"freeze","init","clear","update"}
                    pkg.query = '';
                    return;
                otherwise
                    error('Package or file name not specified.');
            end
        end

        ii = 1;
        while ii <= numel(varargin)
            arg = string(varargin{ii});
            switch lower(arg)
                % name-value pairs
                case {"url","-u"}
                    ii = ii + 1;
                    pkg.url = valueAt(varargin, ii, arg);
                case {"query","-q"}
                    ii = ii + 1;
                    pkg.query = valueAt(varargin, ii, arg);
                case {"infile","-i"}
                    ii = ii + 1;
                    opts.inFile = valueAt(varargin, ii, arg);
                case {"outfile","-o"}
                    ii = ii + 1;
                    opts.outFile = valueAt(varargin, ii, arg);
                case {"install-dir","-d"}
                    ii = ii + 1;
                    opts.installDir = valueAt(varargin, ii, arg);
                    opts.installDirOverride = true;
                case {"collection","-c"}
                    ii = ii + 1;
                    opts.collection = valueAt(varargin, ii, arg);
                    pkg.collection = opts.collection;
                case {"internal-dir","-n"}
                    ii = ii + 1;
                    pkg.internalDir = valueAt(varargin, ii, arg);
                case {"release-tag","-t"}
                    ii = ii + 1;
                    pkg.releaseTag = valueAt(varargin, ii, arg);
                % flags
                case {"--force","-f"}
                    opts.force = true;
                case "--approve"
                    opts.approve = true;
                case {"--dry-run","--debug"} % --debug is the old name
                    opts.dryRun = true;
                case "--no-paths"
                    pkg.addPath = false;
                    opts.noPaths = true;
                case "--all-paths"
                    pkg.addAllDirsToPath = true;
                    opts.addAllDirsToPath = true;
                case "--copy"
                    opts.copy = true;
                case {"--local","--use-local","-e"} % pim 2 / early pim 3 syntax
                    warning('pim:deprecatedOption', ['''%s'' is no longer needed and is ignored. A folder given with -u ' ...
                        'is used where it is; add --copy to copy it instead.'], arg);
                otherwise
                    if ii == 1
                        % the package name must be the first argument
                        pkg.name = arg;
                        pkg.query = pkg.name;
                    else
                        error('pim:unknownArgument', 'Did not recognize argument ''%s''.', arg);
                    end
            end
            ii = ii + 1;
        end

        % a url that is a folder on this computer is a local package: used
        % where it is, or copied with --copy. (A folder whose name ends in .git
        % is cloned as a git repository, unless --copy says to copy it.)
        if pkg.url ~= "" && isFolderPath(pkg.url) && (opts.copy || ~endsWith(lower(pkg.url), ".git"))
            opts.localInstall = true;
            pkg.localInstall = true;
            opts.localInstallUseLocal = ~opts.copy;
            pkg.noRmdirOnUninstall = ~opts.copy;
        end

        end
    end

    methods(Static)
        function [pkg,opts] = Default()
            pkg = PimPackage();
            opts = PimOpts();
            % hidden per-user folder by default (see pimutil.defaultInstallDir)
            opts.installDir = pimutil.defaultInstallDir();
            opts.collection = pkg.collection;
        end
    end
end

function value = valueAt(args, ii, name)
% value following the name-value argument NAME, which is at position ii-1
if ii > numel(args)
    error('No value was given for ''%s''. Name-value pair arguments require a name followed by a value.', name);
end
value = args{ii};
end

function yes = isFolderPath(p)
% true if p is a folder on this computer (relative to the current folder)
[found, info] = fileattrib(char(p));
yes = found && isfolder(info.Name);
end
