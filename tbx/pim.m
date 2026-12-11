function pim(action, varargin)
%pim Matlab Package Manager
% function pim(ACTION, varargin)
%
% ACTION can be any of the following:
%   'init'      add all installed packages to path
%   'search'    finds a url for a package by name (searches Github)
%   'install'   installs a package by name
%   'uninstall' removes a package by name
%   'update'    reinstalls the latest version of a package (or of all packages)
%   'freeze'    list all installed packages, as a requirements file
%   'clear'     uninstalls all packages
%   'version'   shows which version of pim is installed
%
% If ACTION is one of 'search', 'install', or 'uninstall', then you must
% provide a package NAME as the next argument (e.g., 'matlab2tikz'). The one
% exception: 'install' with a url (-u) can leave the name out. pim then uses
% the name on line 2 of the package's version.txt, or failing that the name
% of its folder (local) or repository (url).
%
% version.txt has the version on line 1 (dotted numbers only, like 1.2.0) and,
% optionally, the package's name on line 2:
%   0.1.0.8
%   baff
%
% A package can list the packages it needs in a file called requirements.txt,
% one per line, in the same format as 'pim install -i' (lines starting with %
% or # are comments). 'pim install' installs what is missing, and warns if an
% installed copy is older than the version asked for:
%   baff                          any installed copy of baff will do
%   baff>=0.1.0                   at least version 0.1.0 (from its version.txt)
%   baff>=0.1.0 -u https://github.com/owner/baff.git -t v0.1.2
%   owner/baff>=0.1.0             shorthand for github.com/owner/baff
% A package already installed (under that name or the name in its version.txt)
% is never replaced, including one used in place (-e). 'pim init' warns about
% needs that are not met; 'pim uninstall' says what needs the package.
%
%
% Examples:
%
%   % Add all installed packages to the path (e.g. to be run at startup)
%   pim init
%
%   % Search Github for a package called 'test'
%   pim search test
%
%   % Install a package called 'test'
%   pim install test
%
%   % Uninstall a package called 'test'
%   pim uninstall test
%
%   % Update 'test', or every installed package
%   pim update test
%   pim update
%
%   % List all installed packages in requirements file format, and save
%   % them to a file that 'pim install -i' can read back
%   pim freeze
%   pim freeze -o requirements.txt
%
%
% To modify the default behavior of the above commands,
% the following optional arguments are available:
%
% name-value arguments:
%   url (-u): optional; if not given, pim searches GitHub for the name. It can
%     also be a folder on this computer, which is used where it is (so edits
%     take effect at once, and uninstalling never deletes it)
%   infile (-i): if set, will run pim on all packages listed in file
%   outfile (-o): file for 'pim freeze' to write to
%   install-dir (-d): where to install package
%   query (-q): if name is different than query
%   release-tag (-t): if url is found on github, this lets user set release tag
%   internal-dir (-n): lets user set which directories inside package to add to path
%   collection (-c): override pim's default package collection ("default")
%     by specifying a custom collection name
%
% arguments that are true if passed (otherwise they are false):
%   --force (-f): replace a package that is already installed, and run its
%     install.m / uninstall.m without asking
%   --approve: when using -i, auto-approve the list of installations without confirming
%   --dry-run: show what an install, uninstall, update or init would do,
%     without changing anything
%   --no-paths: no paths are added after installing (default if -c is specified)
%   --all-paths: add path to all subfolders in package
%   --copy: copy a local folder given with -u into pim's install folder, instead
%     of using it where it is
%
% For more help, or to report an issue, see <a href="matlab:
% web('https://github.com/mobeets/mpm')">the pim Github page</a>.
%

% no arguments: say which version this is, then print the help
if nargin < 1
    fprintf('%s\n\n', versionText());
    help(which('pim')); % ('help pim' can show the package overview instead of this text)
    return;
end
if (ischar(action) || isstring(action)) && any(strcmpi(action, ["version" "--version"]))
    fprintf('%s\n', versionText());
    return;
end

% parse and validate command line args
[pkg, opts] = PimOpts.Default();
[pkg, opts] = opts.Parse(pkg, action, varargin{:});
validateArgs(pkg, opts);
if opts.dryRun
    fprintf('Dry run: nothing will be installed, removed or changed.\n');
end

% installing from requirements
if ~(opts.inFile == "")
    % read filename, and call pim for all lines in this file
    readRequirementsFile(opts.inFile, opts);
    return;
end

opts.meta = getMetadata();

switch lower(opts.action)
    case 'init'
        initPaths(opts);
    case 'freeze'
        freezePackages(opts);
    case 'search'
        findUrl(pkg);
    case 'uninstall'
        [~, ix] = indexInMetadata(pkg, opts.meta);
        if ~any(ix)
            fprintf('No previous versions of ''%s'' installed by pim were found.\n', pkg.name);
        else
            removePackages(opts.meta(ix), opts);
        end
    case 'clear'
        removePackages(opts.meta, opts);
    case 'install'
        chooseName(pkg, opts);
        installPackage(pkg, opts);
    case 'update'
        updatePackages(pkg, opts);
end
end


function text = versionText()
v = pimutil.pimVersion();
if v == ""
    text = "pim (version unknown)";
else
    text = "pim " + v;
end
end

%% actions

function initPaths(opts)
% make the path match the installed packages: drop folders of a package that
% are no longer wanted (e.g. after its pathlist.txt changed), add the rest
if isempty(opts.meta)
    fprintf('No packages found.\n');
    return;
end
removeStalePaths(opts);
count = 0;
for ii = 1:numel(opts.meta)
    if opts.meta(ii).UpdatePath(opts.dryRun)
        count = count + 1;
    end
end
if opts.dryRun
    fprintf('Would add paths for %d package(s).\n', count);
else
    fprintf('Added paths for %d package(s).\n', count);
end
warnAboutDependencies(opts);
end

function removeStalePaths(opts)
% Take folders off the path that are inside an installed package but are not
% among the folders pim would add for it. Anything outside the packages'
% folders (MATLAB's own, your own addpath calls) is left alone.
pkgs = opts.meta([opts.meta.addPath]); % packages whose path pim manages
if isempty(pkgs)
    return;
end
roots = strings(0);
wanted = strings(0);
for pkg = pkgs
    roots(end+1) = normalisePath(pkg.installDir); %#ok<AGROW>
    for ii = 1:numel(pkg.mdir)
        d = fullfile(pkg.installDir, pkg.mdir(ii));
        wanted(end+1) = normalisePath(d); %#ok<AGROW>
        if pkg.addAllDirsToPath
            sub = string(strsplit(genpath(d), pathsep));
            wanted = [wanted normalisePath(sub(strlength(sub) > 0))]; %#ok<AGROW>
        end
    end
end
roots = roots(strlength(roots) > 0);

for entry = string(strsplit(path, pathsep))
    norm = normalisePath(entry);
    inPackage = any(norm == roots | startsWith(norm, roots + filesep));
    if inPackage && ~any(norm == wanted)
        if opts.dryRun
            fprintf('Would remove from path: ''%s''\n', entry);
        else
            fprintf('Removing path (no longer wanted by its package): ''%s''\n', entry);
            rmpath(char(entry));
        end
    end
end
end

function out = normalisePath(p)
% compare paths regardless of trailing separators, / vs \ and (on Windows) case
out = string(p);
if ispc
    out = lower(strrep(out, '/', filesep));
end
out = regexprep(out, '[\\/]+$', '');
end

function freezePackages(opts)
% list installed packages as lines of a requirements file, so that
% 'pim install -i <file>' installs them again
lines = strings(0);
for ii = 1:numel(opts.meta)
    line = opts.meta(ii).toRequirementsLine(opts.installDir);
    if opts.meta(ii).version ~= ""
        % the installed version (from the package's version.txt); install ignores it
        line = line + "  % " + opts.meta(ii).version;
    end
    lines(end+1) = line; %#ok<AGROW>
end

if opts.outFile == ""
    % on screen: just the lines (so they can be copied into a file)
    if isempty(lines)
        fprintf('%% (no packages installed)\n');
    end
    for ii = 1:numel(lines)
        fprintf('%s\n', lines(ii));
    end
    return;
end
% a saved file says what it is
lines = ["% Packages installed by pim. Install them again with: pim install -i <this file>" lines];
if isempty(opts.meta)
    lines(end+1) = "% (no packages installed)";
end
fid = fopen(opts.outFile, 'w');
if fid < 0
    error('pim:cannotWrite', 'Could not open ''%s'' for writing.', opts.outFile);
end
closeFile = onCleanup(@() fclose(fid));
for ii = 1:numel(lines)
    fprintf(fid, '%s\n', lines(ii));
end
fprintf('Wrote %d package(s) to ''%s''.\n', numel(opts.meta), opts.outFile);
end

function removePackages(pkgs, opts)
% list what will be removed, confirm, then remove it
if isempty(pkgs)
    fprintf('No packages are installed.\n');
    return;
end
fprintf('The following package(s) will be removed:\n');
for pkg = pkgs
    fprintf(' - %s\n', describePackage(pkg));
    if pkg.noRmdirOnUninstall
        fprintf('     %s (folder is kept: pim did not copy it)\n', pkg.installDir);
    else
        fprintf('     %s (folder is deleted)\n', pkg.installDir);
    end
end
reportDependants(pkgs, opts);
if opts.dryRun
    fprintf('Dry run: nothing was removed.\n');
    return;
end
if ~opts.force && ~pimutil.confirm()
    fprintf('Forget I asked.\n');
    return;
end
for pkg = pkgs
    pkg.remove(opts);
end
keep = ~ismember([opts.meta.name], [pkgs.name]);
saveMetadata(opts.meta(keep));
fprintf('Uninstallation complete.\n');
end

function isOk = installPackage(pkg, opts)
% install one package and record it in the package list
isOk = false;
if pkg.installDir == ""
    pkg.installDir = fullfile(opts.installDir, pkg.name);
end
% (a guessed name may change once the package has been downloaded, so
% PimPackage.install checks for a clash again by then)
if ~pkg.nameIsGuess && ~(opts.force || opts.replace) && alreadyInstalled(pkg, opts)
    return;
end

if opts.dryRun
    fprintf('Would install ''%s''.\n', pkg.name);
else
    fprintf('Installing ''%s''.\n', pkg.name);
end
% get url
if pkg.url == ""
    pkg.url = findUrl(pkg);
    pkg.searched = true;
    if pkg.url == ""
        return;
    end
end

if opts.dryRun
    if ~opts.localInstall
        fprintf('Would download ''%s'' to ''%s''.\n', pkg.url, pkg.installDir);
    elseif opts.localInstallUseLocal
        fprintf('Would use the local folder ''%s'' where it is.\n', pkg.url);
    else
        fprintf('Would copy the local folder ''%s'' to ''%s''.\n', pkg.url, pkg.installDir);
    end
    if opts.localInstall
        previewDependencies(pkg.url, opts);
    else
        fprintf('Its requirements.txt, if it has one, is checked after the download.\n');
    end
    return;
end

% download package and add to metadata
if ~opts.localInstall
    fprintf('Downloading ''%s''.\n', pkg.url);
else
    fprintf('Installing local package ''%s''.\n', pkg.name);
end
[~, ix] = indexInMetadata(pkg, opts.meta);
previous = opts.meta(find(ix, 1)); % what is being replaced, if anything
% take the old copy off the path before it is moved or deleted (otherwise
% MATLAB warns that it removed a missing folder from the path)
if ~isempty(previous)
    previous.UpdatePath(false, isRemove=true);
end
try
    isOk = pkg.install(opts);
catch err
    restorePaths(previous);
    rethrow(err);
end
if isOk
    addToMetadata(pkg);
    checkNames(pkg, opts);
    if ~opts.noPaths
        fprintf('Updating paths.\n');
        pkg.UpdatePath(false);
    end
    checkDependencies(pkg, opts);
else
    restorePaths(previous);
end
end

function chooseName(pkg, opts)
% When no name was typed (pim install -u <url or folder>), pick one: the
% name on line 2 of a local folder's version.txt, else the folder's name
% or the repository / file name in the url.
if pkg.name ~= ""
    return;
end
if opts.localInstall
    [found, info] = fileattrib(pkg.url);
    if ~found || ~isfolder(info.Name)
        error('pim:localNotFound', 'Provided path to local directory does not exist: ''%s''.', pkg.url);
    end
    folder = string(info.Name);
    declared = pimutil.readVersionFile(folder).name;
    if declared ~= ""
        pkg.name = declared;
        fprintf('Using the name ''%s'' from version.txt.\n', pkg.name);
    else
        pkg.name = pimutil.nameFromSource(folder, true);
        if pkg.name ~= ""
            fprintf(['No name in version.txt: using ''%s'', the name of the folder. If other ' ...
                'packages need it under another name, put that name on line 2 of version.txt.\n'], pkg.name);
        end
    end
else
    % only a guess: after the download PimPackage.install takes the name
    % from the package's version.txt if it has one
    pkg.name = pimutil.nameFromSource(pkg.url, false);
    pkg.nameIsGuess = pkg.name ~= "";
end
if pkg.name == ""
    error('pim:noName', ['Could not work out a package name from ''%s''. ' ...
        'Give one: pim install <name> -u ...  (a name is letters, digits, _ - or ., starting with a letter)'], pkg.url);
end
pkg.query = pkg.name;
end

function checkNames(pkg, opts)
% warn if what pim calls the package differs from what its version.txt
% calls it, or if another installed package already goes by the same name
declared = pkg.declaredName;
if declared ~= "" && ~strcmpi(declared, pkg.name)
    warning('pim:nameMismatch', ['Installed as ''%s'', but its version.txt calls it ''%s''. ' ...
        'To install it as ''%s'', leave the name out: pim install -u ...'], ...
        pkg.name, declared, declared);
end
mine = unique(lower([pkg.name declared]));
mine = mine(mine ~= "");
for other = opts.meta
    if strcmpi(other.name, pkg.name)
        continue; % the copy being replaced
    end
    theirs = lower([other.name other.declaredName]);
    shared = intersect(mine, theirs);
    if ~isempty(shared)
        warning('pim:duplicateName', ['''%s'' and ''%s'' both go by the name ''%s''. ' ...
            'Only one of them should be installed: pim uninstall one.'], pkg.name, other.name, shared(1));
    end
end
end

function restorePaths(previous)
% After a failed replacement the old copy has been put back (see
% PimPackage.install), so put it back on the path too.
if ~isempty(previous)
    previous.UpdatePath(false);
end
end

function updatePackages(pkg, opts)
% reinstall packages from where they came from, to get their latest version
if pkg.name == ""
    entries = opts.meta;
else
    [~, ix] = indexInMetadata(pkg, opts.meta);
    entries = opts.meta(ix);
    if isempty(entries)
        fprintf('No previous versions of ''%s'' installed by pim were found.\n', pkg.name);
        return;
    end
end
if isempty(entries)
    fprintf('No packages are installed.\n');
    return;
end

opts.replace = true; % replace the old copy, but keep asking before running its install.m
for old = entries
    if old.isInPlace()
        fprintf(['''%s'' is used in place from ''%s'' (installed with -e), so there is nothing to update. ' ...
            'Its path folders are re-read from pathlist.txt whenever pim runs, e.g. ''pim init''.\n'], old.name, old.installDir);
        continue;
    end
    % same package, same tag, same place
    new = PimPackage.fromStruct(old.toStruct());
    if old.searched
        new.url = ""; % found by searching, so search again for the newest release
        new.searched = false;
    end
    thisOpts = opts;
    thisOpts.localInstall = old.localInstall;
    if opts.dryRun
        fprintf('Would update ''%s''.\n', describePackage(old));
    else
        fprintf('Updating ''%s''.\n', describePackage(old));
    end
    installPackage(new, thisOpts);
end
end

function skip = alreadyInstalled(pkg, opts)
% true if pkg is installed already (and says why it isn't being installed again)
skip = false;
[~, ix] = indexInMetadata(pkg, opts.meta);
if ~any(ix)
    return;
end
skip = true;
old = opts.meta(find(ix, 1));
if old.releaseTag == pkg.releaseTag
    fprintf(['''%s'' is already installed (%s). Use --force to reinstall it, ' ...
        'or ''pim update %s'' to get the latest version.\n'], pkg.name, installedText(old), pkg.name);
else
    warning('pim:alreadyInstalled', ...
        '''%s'' is already installed (%s), not %s as requested. Use --force to replace it.', ...
        pkg.name, installedText(old), tagText(pkg.releaseTag));
end
end

function text = installedText(pkg)
text = tagText(pkg.releaseTag);
if pkg.version ~= ""
    text = text + ", version " + pkg.version;
end
end

function text = tagText(tag)
if tag == ""
    text = "no tag";
else
    text = "tag " + tag;
end
end

function text = describePackage(pkg)
text = pkg.name;
if ~(pkg.releaseTag == "")
    text = text + "==" + pkg.releaseTag;
end
if pkg.version ~= ""
    text = text + " (version " + pkg.version + ")";
end
end


%% dependencies (the requirements.txt a package ships with)

function checkDependencies(pkg, opts)
% after pkg is installed: install what its requirements.txt lists that is
% missing, and warn about what is installed but too old
deps = readDependencies(pkg.installDir);
if isempty(deps)
    return;
end
fprintf('''%s'' needs %d other package(s): checking.\n', pkg.name, numel(deps));
for dep = deps
    have = findInstalled(dep.name, getMetadata());
    if isempty(have)
        installDependency(pkg, dep, opts);
        have = findInstalled(dep.name, getMetadata());
        if isempty(have)
            continue; % it has said why
        end
    else
        fprintf('''%s'' is already installed (%s).\n', dep.name, installedText(have));
    end
    reportDependency(pkg.name, dep, have, true);
end
end

function installDependency(parent, dep, opts)
% install one needed package, in the same install folder and collection as
% the package that needs it. --force is not passed on: a package that is
% already there is never replaced.
fprintf('Installing ''%s'', needed by ''%s''.\n', dep.name, parent.name);
args = [{char(dep.name)} dep.args {'-d', char(opts.installDir)}];
if ~strcmpi(opts.collection, 'default')
    args = [args {'-c', char(opts.collection)}];
end
try
    [dpkg, dopts] = PimOpts.Default();
    [dpkg, dopts] = dopts.Parse(dpkg, 'install', args{:});
    validateArgs(dpkg, dopts);
    if dopts.localInstall
        error('pim:dependencyFolder', ['its url is a folder on this computer, which a package''s ' ...
            'requirements.txt can''t ask for. Use a url, or install the folder yourself.']);
    end
    dopts.meta = getMetadata();
    chooseName(dpkg, dopts);
    isOk = installPackage(dpkg, dopts);
catch err
    warning('pim:dependencyFailed', 'Could not install ''%s'', needed by ''%s'': %s', ...
        dep.name, parent.name, err.message);
    return;
end
if ~isOk
    warning('pim:dependencyFailed', ['Could not install ''%s'', needed by ''%s''. ' ...
        'Install it yourself: pim install %s'], dep.name, parent.name, dep.name);
end
end

function reportDependency(parentName, dep, have, checkTag)
% warn if the installed package have doesn't meet what parentName asks for
if dep.minVersion ~= ""
    if have.version == ""
        warning('pim:dependencyNoVersion', ['''%s'' needs ''%s'' version %s or newer, but the installed ' ...
            '''%s'' has no version on line 1 of its version.txt, so this can''t be checked.'], ...
            parentName, dep.name, dep.minVersion, have.name);
    elseif pimutil.compareVersions(have.version, dep.minVersion) < 0
        warning('pim:dependencyTooOld', ['''%s'' needs ''%s'' version %s or newer, but version %s is installed. ' ...
            'Update it with: pim update %s'], parentName, dep.name, dep.minVersion, have.version, have.name);
    end
end
if checkTag && dep.tag ~= "" && ~have.isInPlace() && have.releaseTag ~= dep.tag
    warning('pim:dependencyTag', ['''%s'' asks for ''%s'' at tag %s, but %s is installed. ' ...
        'The installed copy is kept. To change it: pim install %s -u <url> -t %s --force'], ...
        parentName, dep.name, dep.tag, tagText(have.releaseTag), dep.name, dep.tag);
end
end

function have = findInstalled(name, meta)
% the installed package that goes by name (its pim name or the name in its version.txt)
have = PimPackage.empty;
for ii = 1:numel(meta)
    if goesBy(meta(ii), name)
        have = meta(ii);
        return;
    end
end
end

function yes = goesBy(pkg, name)
yes = pimutil.sameName(name, pkg.name) || pimutil.sameName(name, pkg.declaredName);
end

function previewDependencies(folder, opts)
% for --dry-run of a local install, where the requirements.txt can be read now
for dep = readDependencies(folder)
    if isempty(findInstalled(dep.name, opts.meta))
        fprintf('Would also install ''%s'' (needed).\n', dep.name);
    else
        fprintf('Needs ''%s'', which is already installed.\n', dep.name);
    end
end
end

function warnAboutDependencies(opts)
% at 'pim init': warn about needed packages that are missing or too old
for pkg = opts.meta
    for dep = readDependencies(pkg.installDir)
        have = findInstalled(dep.name, opts.meta);
        if isempty(have)
            warning('pim:missingDependency', ['''%s'' needs ''%s'', which is not installed. ' ...
                'Install it with: pim install %s'], pkg.name, dep.name, strjoin([dep.name string(dep.args)], " "));
        else
            reportDependency(pkg.name, dep, have, false);
        end
    end
end
end

function reportDependants(pkgs, opts)
% before uninstalling: say which of the packages staying installed need these
for other = opts.meta
    if any(arrayfun(@(p) strcmpi(p.name, other.name), pkgs))
        continue; % going too
    end
    for dep = readDependencies(other.installDir)
        for pkg = pkgs
            if goesBy(pkg, dep.name)
                fprintf('   Note: ''%s'' needs ''%s'' (its requirements.txt).\n', other.name, pkg.name);
            end
        end
    end
end
end

%% package list, stored in the MATLAB preferences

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
% the package list, without packages whose folders have gone
meta = loadMetadata();

cleanPackages = PimPackage.empty;
for ii = 1:numel(meta)
    package = meta(ii);
    package.refreshPathFolders(); % re-reads pathlist.txt of packages used in place (-e)

    dirPaths = fullfile(package.installDir, package.mdir);
    if all(isfolder(dirPaths))
        cleanPackages(end+1) =  package; %#ok<AGROW>
    end
end
meta = cleanPackages;
end

function [ind, ix] = indexInMetadata(package, meta)
if isempty(meta)
    ind = []; ix = [];
    return;
end
ix = ismember(lower([meta.name]), lower(package.name)); % names ignore case, like Windows folders
ind = find(ix, 1, 'first');
end

function addToMetadata(package)
% update the saved package list to include package, replacing any older
% entry. Reads the list afresh so several installs in a row all stick.
meta = getMetadata();

[~, ix] = indexInMetadata(package, meta);
if any(ix)
    meta = meta(~ix);
    fprintf('Replacing previous version in metadata in ''%s''\n', package.name);
else
    fprintf('Adding package to metadata in ''%s''.\n', package.name);
end
meta = [meta package];

saveMetadata(meta)
end
