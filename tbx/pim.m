function pim(action, varargin)
%pim Matlab Package Manager
% function pim(ACTION, varargin)
%
% ACTION can be any of the following:
%   'init'      add all installed packages in default install directory to path
%   'search'    finds a url for a package by name (searches Github and File Exchange)
%   'install'   installs a package by name
%   'uninstall' installs a package by name
%   'freeze'    list all installed packages (optional: in install-dir)
%   'set'       change options for an already installed package
%
% If ACTION is one of 'search', 'install', or 'uninstall', then you must
% provide a package NAME as the next argument (e.g., 'matlab2tikz')
%
%
% Examples:
%
%   % Add all installed packages to the path (e.g. to be run at startup)
%   pim init
%
%   % Search for a package called 'test' on Matlab File Exchange
%   pim search test
%
%   % Install a package called 'test'
%   pim install test
%
%   % Uninstall a package called 'test'
%   pim uninstall test
%
%   % List all installed packages
%   pim freeze
%
%
% To modify the default behavior of the above commands,
% the following optional arguments are available:
%
% name-value arguments:
%   url (-u): optional; if does not exist, must search
%   infile (-i): if set, will run pim on all packages listed in file
%   install-dir (-d): where to install package
%   query (-q): if name is different than query
%   release-tag (-t): if url is found on github, this lets user set release tag
%   internal-dir (-n): lets user set which directories inside package to add to path
%   collection (-c): override pim's default package collection ("default")
%     by specifying a custom collection name
%
% arguments that are true if passed (otherwise they are false):
%   --github-first (-g): check github for url before matlab fileexchange
%   --force (-f): install package even if name already exists in InstallDir
%   --approve: when using -i, auto-approve the installation without confirming
%   --debug: do not install anything or update paths; just pretend
%   --no-paths: no paths are added after installing (default if -c is specified)
%   --all-paths: add path to all subfolders in package
%   --local: url is a path to a local directory to install (add '-e' to not copy)
%   --use-local (-e): skip copy operation during local install
%
% For more help, or to report an issue, see <a href="matlab:
% web('https://github.com/mobeets/mpm')">the pim Github page</a>.
%

% print help info if no arguments were provided
if nargin < 1
    help pim;
    return;
end

% parse and validate command line args
[pkg, opts] = PimOpts.Default();
[pkg, opts] = opts.Parse(pkg, action, varargin{:});
validateArgs(pkg, opts);
if opts.debug
    warning('Debug mode. No packages will actually be installed, or added to metadata or paths.');
end

% installing from requirements
if ~(opts.inFile == "")
    % read filename, and call pim for all lines in this file
    readRequirementsFile(opts.inFile, opts);
    return;
end

% load metadata
opts.meta = getMetadata();

% pim init
if strcmpi(opts.action, 'init')
    opts.updatePimPaths = true;
    updatePaths(opts);
    return;
end

% pim freeze
if strcmpi(opts.action, 'freeze')
    listPackages(opts);
    return;
end

% pim search
if strcmpi(opts.action, 'search')
    findUrl(pkg, opts);
    return;
end

% pim uninstall
if strcmpi(opts.action, 'uninstall')
    removePackage(pkg, opts);
    return;
end

if strcmpi(opts.action, 'clear')
    pkgs = [opts.meta];
    names = [pkgs.name];
    fprintf('Removing %s package(s) named ''%s''.\n', string(numel(names)), strjoin(names,', '));
    if ~opts.force && ~pimutil.confirm()
        fprintf('Forget I asked.\n');
        return;
    end
    opts.force = true;
    for i = pkgs
        removePackage(i, opts);
    end
    saveMetadata(PimPackage.empty);
    return;
end

if strcmpi(opts.action, 'install')
    pkg.installDir = fullfile(opts.installDir, pkg.name);
    fprintf('Creating ''%s'' collection.\n', pkg.name);
    % get url
    if pkg.url == ""
        pkg.url = findUrl(pkg, opts);
    end
    % download package and add to metadata
    if pkg.url ~= ""
        if ~opts.localInstall
            fprintf('Downloading ''%s''.\n', pkg.url);
        else
            fprintf('Installing local package ''%s''.\n', pkg.name);
        end
        isOk = pkg.install(opts);
        if isOk
            opts.meta = addToMetadata(pkg, opts.meta);
            if ~opts.noPaths
                fprintf('Updating paths.\n');
                pkg.UpdatePath(opts.debug);
            end
        end
    end
    return
end
end


function removePackage(pkg, opts)
[~, ix] = indexInMetadata(pkg, opts.meta);
if ~any(ix)
    fprintf('No previous versions of ''%s'' installed by pim were found.\n', pkg.name);
    return;
end
pkg = opts.meta(ix);
pkg.remove(opts);
% write new metadata to file
opts.meta = opts.meta(~ix);
saveMetadata(opts.meta)
fprintf('Uninstallation complete.\n');
end

function listPackages(opts)
if isempty(opts.meta)
    fprintf('No packages currently installed to ''%s''.\n', opts.installDir);
    return;
end
fprintf('Packages currently installed to ''%s'':\n', opts.installDir);
for ii = 1:numel(opts.meta)
    package = opts.meta(ii);
    packageName = package.name;
    if ~(package.releaseTag == "")
        packageName = packageName + "==" + package.releaseTag; %#ok<*AGROW>
    end
    downloaded = package.downloadDate;
    if isdatetime(downloaded)
        downloaded = string(downloaded, "dd-MMM-yyyy HH:mm:ss");
    end
    out = " - " + packageName + " (" + string(downloaded) + ")";
    cdir = fileparts(package.installDir);
    if ~strcmpi(cdir, opts.installDir)
        out = out +  " : " + package.installDir;
    end
    disp(out);
end
end



function saveMetadata(meta)
% store as plain structs rather than PimPackage objects (see PimPackage.toStruct)
if isempty(meta)
    s = struct.empty;
else
    s = arrayfun(@(p) p.toStruct(), meta);
end
setpref(pimutil.prefGroup(),'meta',s)
end

function meta = loadMetadata()
% Read metadata from prefs. Older versions of pim stored PimPackage objects;
% those are converted to structs here, keeping a backup of the original list.
% If the stored value can't be read we stop rather than start empty, because
% the next install would overwrite (and lose) the user's package list.
group = pimutil.prefGroup();
meta = PimPackage.empty;
if ~ispref(group,'meta')
    return;
end
try
    stored = getpref(group,'meta');
catch err
    error('pim:metadataUnreadable', ...
        ['Could not read pim''s package list from your MATLAB preferences (%s).\n' ...
         'Your installed packages are untouched. To reset the list run:\n' ...
         '    rmpref(''%s'',''meta'')'], err.message, group);
end
if isa(stored, 'PimPackage')
    meta = stored(:)';
    if ~ispref(group,'meta_backup') % keep the first (original) backup only
        setpref(group,'meta_backup',arrayfun(@(p) p.toStruct(), meta));
    end
    saveMetadata(meta);
elseif isstruct(stored)
    for ii = 1:numel(stored)
        meta(end+1) = PimPackage.fromStruct(stored(ii)); %#ok<AGROW>
    end
else
    error('pim:metadataUnreadable', ...
        ['pim''s package list in your MATLAB preferences has an unexpected format (%s).\n' ...
         'Your installed packages are untouched. To reset the list run:\n' ...
         '    rmpref(''%s'',''meta'')'], class(stored), group);
end
end

function [meta] = getMetadata()
meta = loadMetadata();

cleanPackages = PimPackage.empty;
for ii = 1:numel(meta)
    package = meta(ii);

    dirPaths = fullfile(package.installDir, package.mdir);
    if all(isfolder(dirPaths))
        cleanPackages(end+1) =  package;
    end
end
meta = cleanPackages;
end

function [ind, ix] = indexInMetadata(package, meta)
if isempty(meta)
    ind = []; ix = [];
    return;
end
ix = ismember([meta.name], package.name);
ind = find(ix, 1, 'first');
end

function meta = addToMetadata(package, meta)
% update metadata file to track all packages installed

[~, ix] = indexInMetadata(package, meta);
if any(ix)
    meta = meta(~ix);
    fprintf('Replacing previous version in metadata in ''%s''\n', package.name);
else
    fprintf('Adding package to metadata in ''%s''.\n', package.name);
end
meta = [meta package];

% write to file
saveMetadata(meta)
end

function updatePaths(opts)
% read metadata file and add all paths listed

% add mdir to path for each package in metadata (optional)
namesAdded = {};
if opts.updatePimPaths
    for ii = 1:numel(opts.meta)
        success = opts.meta(ii).UpdatePath(opts.debug);
        if success
            namesAdded = [namesAdded opts.meta(ii).name];
        end
    end
end
if numel(opts.meta) == 0
    fprintf('No packages found in collection.\n');
else
    fprintf('Added paths for %s package(s).\n', num2str(numel(opts.meta)));
end

% also add all folders listed in install-dir (optional)
if opts.updateAllPaths
    c = updateAllPaths(opts, namesAdded);
    fprintf('Added paths for %s additional package(s).\n', num2str(c));
end
end

function c = updateAllPaths(opts, namesAlreadyAdded)
% adds all directories inside installDir to path
%   ignoring those already added
%
c = 0;
fs = dir(opts.installDir); % get names of everything in install dir
fs = {fs([fs.isdir]).name}; % keep directories only
fs = fs(~strcmp(fs, '.') & ~strcmp(fs, '..')); % ignore '.' and '..'
for ii = 1:numel(fs)
    f = fs{ii};
    if ~ismember(f, namesAlreadyAdded)
        if ~opts.debug
            dirPath = fullfile(opts.installDir, f);
            fprintf('Adding to path: ''%s''\n', dirPath);
            addpath(dirPath);
        end
        c = c + 1;
    end
end
end




