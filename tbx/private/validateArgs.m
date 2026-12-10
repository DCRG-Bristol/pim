function isOk = validateArgs(pkg, opts)
    isOk = true;
    if strcmpi(opts.action, 'init')
        return;
    end
    noNameNeeded = ["freeze" "clear" "update"];
    if pkg.name == "" && opts.inFile == ""
        % (install can leave the name out when it has a url to take it from)
        canUseUrl = strcmpi(opts.action, 'install') && pkg.url ~= "";
        if ~ismember(lower(opts.action), noNameNeeded) && ~canUseUrl
            error('pim:noName', 'Package or file name not specified.');
        end
    end
    if contains(pkg.url, "mathworks.com/matlabcentral/fileexchange", IgnoreCase=true)
        error('pim:fileExchangeUnsupported', ...
            ['MATLAB File Exchange is not supported (its download links no longer work). ' ...
             'Most File Exchange entries link to a GitHub repository: use that repository''s url instead, ' ...
             'e.g. pim install name -u https://github.com/owner/repo.git']);
    end
    if ~(opts.inFile == "")
        assert(pkg.name == "", 'Cannot specify <name> if installing from a file with the ''in-file'' option.');
        assert(pkg.url == "", 'Cannot specify ''--url'' if installing from a file with the ''in-file'' option.');
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' if installing from a file with the ''--in-file'' option.');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' if installing from a file with the ''in-file'' option.');
    else
        assert(~opts.approve, 'Cannot specify ''--approve'' without installing from a file with the ''in-file'' option.');
    end
    if opts.outFile ~= ""
        assert(strcmpi(opts.action, 'freeze'), 'Can only specify ''--outfile'' with ''pim freeze''.');
    end
    if strcmpi(opts.action, 'uninstall')
        assert(pkg.url == "", 'Cannot specify ''--url'' in ''pim %s''', 'uninstall');
        % assert(pkg.query == "", 'Cannot specify ''--query'' in ''pim %s''', 'uninstall'));
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' in ''pim %s''', 'uninstall');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' in ''pim %s''', 'uninstall');
    end
    if strcmpi(opts.action, 'update')
        % an update repeats the original install, so there is nothing to override
        assert(pkg.url == "", 'Cannot specify ''--url'' in ''pim %s''', 'update');
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' in ''pim %s''', 'update');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' in ''pim %s''; use ''pim install --force'' to change it.', 'update');
    end
    if strcmpi(opts.action, 'search')
        assert(~opts.force, 'Cannot combine ''--force'' option with ''--%s''.', 'search');
    end
    if strcmpi(opts.action, 'freeze')
        assert(~opts.force, 'Cannot combine ''--force'' option with ''--%s''.', 'freeze');
        assert(pkg.url == "", 'Cannot specify ''--url'' in ''pim %s''', 'freeze');
        assert(pkg.query == "", 'Cannot specify ''--query'' in ''pim %s''', 'freeze');
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' in ''pim %s''', 'freeze');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' in ''pim %s''', 'freeze');
    end
    if opts.copy
        assert(opts.inFile == "", 'Cannot use ''--copy'' with ''-i''. Put ''--copy'' on the lines of the file that need it.');
        if ~opts.localInstall
            error('pim:copyNeedsFolder', '''--copy'' is for copying a folder on this computer: give its path with ''-u''.');
        end
    end
end
