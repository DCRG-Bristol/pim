function isOk = validateArgs(pkg, opts)
    isOk = true;
    if strcmpi(opts.action, 'init')
        return;
    end
    if pkg.name == "" && opts.inFile == ""
        if ~strcmpi(opts.action, 'freeze') && ~strcmpi(opts.action, 'clear')
            error('Package or file name not specified.');
        end
    end
    if ~(opts.inFile == "")
        assert(pkg.name == "", 'Cannot specify <name> if installing from a file with the ''in-file'' option.');
        assert(pkg.url == "", 'Cannot specify ''--url'' if installing from a file with the ''in-file'' option.');
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' if installing from a file with the ''--in-file'' option.');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' if installing from a file with the ''in-file'' option.');
        assert(~opts.searchGithubFirst, 'Cannot specify ''--github-first'' if installing from a file with the ''in-file'' option.');
    else
        assert(~opts.approve, 'Cannot specify ''--approve'' without installing from a file with the ''in-file'' option.');
    end
    if strcmpi(opts.action, 'uninstall')
        assert(pkg.url == "", 'Cannot specify ''--url'' in ''pim %s''', 'uninstall');
        % assert(pkg.query == "", 'Cannot specify ''--query'' in ''pim %s''', 'uninstall'));
        assert(pkg.internalDir == "", 'Cannot specify ''--internal-dir'' in ''pim %s''', 'uninstall');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' in ''pim %s''', 'uninstall');
        assert(~opts.searchGithubFirst, 'Cannot specify ''--github-first'' in ''pim %s''', 'uninstall');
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
        assert(~opts.searchGithubFirst, 'Cannot specify ''--github-first'' in ''pim %s''', 'freeze');
    end
    if strcmpi(opts.action, 'set')
        assert(~opts.force, 'Cannot combine ''--force'' option with ''--%s''.', 'set');
        assert(pkg.url == "", 'Cannot specify ''--url'' in ''pim %s''', 'set');
        assert(pkg.query == "", 'Cannot specify ''--query'' in ''pim %s''', 'set');
        assert(pkg.releaseTag == "", 'Cannot specify ''--release-tag'' in ''pim %s''', 'set');
        assert(~opts.searchGithubFirst, 'Cannot specify ''--github-first'' in ''pim %s''', 'set');
    end
    if opts.localInstall
        assert(~(pkg.url == ""), 'Must specify local path with ''-u'' when using the ''--local'' options.');
    end
    if opts.localInstallUseLocal
        assert(opts.localInstall, 'Can only specify ''--use-local'' when using the ''--local'' option.');
    end
end