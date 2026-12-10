function isOk = fetchPackage(pkg, opts)
% Put the package's files into pkg.installDir: copy a local folder, git clone
% (non-GitHub .git urls) or download a zip (GitHub and any other zip url).
% Returns false if that failed.

if opts.localInstall
    isOk = copyLocal(pkg, opts);
elseif endsWith(pkg.url, '.git') && ~contains(pkg.url, 'github.com')
    isOk = checkoutFromUrl(pkg);
else
    % GitHub .git urls are rewritten to a zipball url (pkg.url is left as given)
    isOk = unzipFromUrl(pkg, handleCustomUrl(pkg.url, pkg.releaseTag));
end
end

function isOk = copyLocal(pkg, opts)
% use a folder that already exists on disk
[found, info] = fileattrib(pkg.url);
if ~found || ~isfolder(info.Name)
    warning('pim:localNotFound', 'Provided path to local directory does not exist: ''%s''. Try providing an absolute path.', pkg.url);
    isOk = false;
    return;
end
% keep the absolute path, so freeze and update work from any current folder
absPath = string(info.Name);
pkg.url = absPath;

if opts.localInstallUseLocal
    % no copy; just track the provided path
    pkg.installDir = absPath;
    isOk = true;
else
    mkdir(pkg.installDir);
    isOk = copyfile(absPath, pkg.installDir);
    if ~isOk
        warning('Error copying directory.');
    end
end
end
