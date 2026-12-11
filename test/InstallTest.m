classdef InstallTest < matlab.unittest.TestCase
    % Tests for pim install / uninstall / update / freeze / search.
    %
    % Run everything:        runtests('InstallTest')
    % Offline tests only:    runtests('InstallTest', Tag='offline')
    % Network tests only:    runtests('InstallTest', Tag='network')
    %
    % Tests install into a temporary folder (see SandboxFixture), not your real
    % pim packages.

    properties (Constant)
        RateLimit = 6  % seconds to wait between GitHub requests
    end

    properties
        RepoDir  % repo root
        PkgDir   % where pim installs packages
        GitRepo  % local git repo used for the non-GitHub clone tests
    end

    methods (TestClassSetup)
        function setupPaths(tc)
            tc.RepoDir = fileparts(fileparts(mfilename('fullpath')));
            tbxDir = fullfile(tc.RepoDir, 'tbx');
            sandbox = SandboxFixture; % never touch the user's real packages or package list
            tc.applyFixture(sandbox);
            tc.PkgDir = char(sandbox.InstallDir);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tbxDir));
            % requirements file is given relative to the repo root
            tc.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(tc.RepoDir));
        end

        function createLocalGitRepo(tc)
            % tagged v1.0.0 (hello.m + v1.0.0), branch develop adds v2.0.0
            tc.GitRepo = tc.makeGitRepo();
        end
    end

    %% GitHub API install (no url)
    methods (Test, TestTags = {'network'})
        function apiLatest(tc)
            tc.install('export_fig');
            tc.verifyPackageFile('export_fig', 'export_fig.m')
            tc.verifyNotEmpty(which('export_fig'))
        end

        function apiTag(tc)
            tc.install('matlab2tikz', '-t', '0.4.7');
            tc.verifyPackageFile('matlab2tikz', 'version-0.4.7')
            tc.verifyNotEmpty(which('matlab2tikz'))
        end

        function apiBranch(tc)
            tc.install('matlab2tikz', '-t', 'develop');
            tc.verifyPackageFile('matlab2tikz', 'test/suites/ACID.Octave.4.2.0.md5')
            tc.verifyNotEmpty(which('matlab2tikz'))
        end

        function apiCommitHash(tc)
            tc.install('matlab2tikz', '-t', 'ca56d9f');
            tc.verifyPackageFile('matlab2tikz', 'version-0.3.3')
            tc.verifyNotEmpty(which('matlab2tikz'))
        end
    end

    %% GitHub url ending in .git (downloaded as a zip)
    methods (Test, TestTags = {'network'})
        function urlDefaultBranch(tc)
            tc.install('matlab2tikz', '-u', tc.m2tUrl);
            tc.verifyPackageFile('matlab2tikz', 'src/matlab2tikz.m')
            tc.verifyNotEmpty(which('matlab2tikz'))
        end

        function urlTag(tc)
            tc.install('matlab2tikz', '-t', '0.4.7', '-u', tc.m2tUrl);
            tc.verifyPackageFile('matlab2tikz', 'version-0.4.7')
        end

        function urlBranch(tc)
            tc.install('matlab2tikz', '-t', 'develop', '-u', tc.m2tUrl);
            tc.verifyPackageFile('matlab2tikz', 'test/suites/ACID.Octave.4.2.0.md5')
        end

        function urlCommitHash(tc)
            tc.install('matlab2tikz', '-t', 'ca56d9f', '-u', tc.m2tUrl);
            tc.verifyPackageFile('matlab2tikz', 'version-0.3.3')
        end
    end

    %% Non-GitHub url ending in .git (git clone) - uses a local repo
    methods (Test, TestTags = {'offline'})
        function cloneDefaultBranch(tc)
            tc.install('hello', '-u', tc.GitRepo);
            tc.verifyPackageFile('hello', 'hello.m')
            tc.verifyNotEmpty(which('hello'))
        end

        function cloneTag(tc)
            tc.install('hello', '-t', 'v1.0.0', '-u', tc.GitRepo);
            tc.verifyPackageFile('hello', 'v1.0.0')
            tc.verifyNotEmpty(which('hello'))
        end

        function cloneBranch(tc)
            tc.install('hello', '-t', 'develop', '-u', tc.GitRepo);
            tc.verifyPackageFile('hello', 'v2.0.0')
            tc.verifyNotEmpty(which('hello'))
        end
    end

    %% Local folder install
    methods (Test, TestTags = {'offline'})
        function localCopy(tc)
            src = tc.makeLocalPackage('localpkg_copy');
            tc.install('localpkg_copy', '-u', src, '--copy');
            tc.verifyPackageFile('localpkg_copy', 'localpkg_copy.m')
            tc.verifyNotEmpty(which('localpkg_copy'))
        end

        function localUseInPlace(tc)
            src = tc.makeLocalPackage('localpkg_inplace');
            tc.install('localpkg_inplace', '-u', src);
            tc.verifyNotEmpty(which('localpkg_inplace'))
            % -e must not copy anything, and uninstall must keep the source
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'localpkg_inplace')))
            pim('uninstall', 'localpkg_inplace', '--force')
            tc.verifyTrue(isfolder(src))
        end
    end

    %% in-place (-e) packages: pathlist.txt is read again, not remembered
    methods (Test, TestTags = {'offline'})
        function inPlacePathlistIsReadAgain(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            pkgDir = fullfile(tmp.Folder, 'pl_pkg');
            for sub = ["a" "b"]
                mkdir(fullfile(pkgDir, sub))
                touch(fullfile(pkgDir, sub, "pl_fn_" + sub + ".m"))
            end
            pathlist = fullfile(pkgDir, 'pathlist.txt');
            writelines("a", pathlist)
            % a folder of your own on the path, which pim must never touch
            other = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            touch(fullfile(other.Folder, 'pl_unrelated.m'))
            addpath(other.Folder)
            tc.addTeardown(@() removeFromPath(other.Folder))
            tc.addTeardown(@() removeFromPath(fullfile(pkgDir, 'a')))
            tc.install('pl_pkg', '-u', pkgDir);
            tc.verifyNotEmpty(which('pl_fn_a'))
            tc.verifyEmpty(which('pl_fn_b'))

            % change pathlist.txt: pim init adds the new folder and drops the old
            writelines("b", pathlist)
            evalc('pim init');
            tc.verifyNotEmpty(which('pl_fn_b'))
            tc.verifyEmpty(which('pl_fn_a'), 'folder no longer in pathlist.txt is off the path')
            tc.verifyNotEmpty(which('pl_unrelated'), 'unrelated path entries are left alone')

            % --dry-run says what it would drop, and drops nothing
            writelines("a", pathlist)
            out = evalc("pim('init', '--dry-run')");
            tc.verifySubstring(out, 'Would remove from path')
            tc.verifyNotEmpty(which('pl_fn_b'))
            writelines("b", pathlist)

            % the folder pim stored at install time can disappear without
            % the package being forgotten
            rmdir(fullfile(pkgDir, 'a'), 's')
            tc.verifySubstring(evalc('pim freeze'), 'pl_pkg')
        end

        function allPathsSubfoldersSurviveInit(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            pkgDir = fullfile(tmp.Folder, 'ap_pkg');
            mkdir(fullfile(pkgDir, 'x', 'y'))
            touch(fullfile(pkgDir, 'ap_root.m'))
            touch(fullfile(pkgDir, 'x', 'y', 'ap_deep.m'))
            tc.addTeardown(@() cellfun(@removeFromPath, cellstr(strsplit(genpath(pkgDir), pathsep))))
            tc.install('ap_pkg', '-u', pkgDir, '--all-paths');
            tc.verifyNotEmpty(which('ap_deep'))
            evalc('pim init');
            tc.verifyNotEmpty(which('ap_deep'), 'sub-folders added by --all-paths are wanted')
            tc.verifyNotEmpty(which('ap_root'))
        end

        function copiedPackagesKeepTheirInstalledPathlist(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            pkgDir = fullfile(tmp.Folder, 'pl_copy');
            for sub = ["a" "b"]
                mkdir(fullfile(pkgDir, sub))
                touch(fullfile(pkgDir, sub, "pl_copy_" + sub + ".m"))
            end
            writelines("a", fullfile(pkgDir, 'pathlist.txt'))
            tc.addTeardown(@() removeFromPath(fullfile(tc.PkgDir, 'pl_copy', 'a')))
            tc.install('pl_copy', '-u', pkgDir, '--copy');
            % editing the original doesn't change the installed copy...
            writelines("b", fullfile(pkgDir, 'pathlist.txt'))
            evalc('pim init');
            tc.verifyEmpty(which('pl_copy_b'))
            % ...until it is updated
            evalc("pim('update', 'pl_copy')");
            tc.verifyNotEmpty(which('pl_copy_b'))
        end
    end

    %% the package name: typed, or from version.txt, or from the folder / url
    methods (Test, TestTags = {'offline'})
        function localNameComesFromVersionFile(tc)
            dir_ = tc.makeNamedPackage('some_folder', "1.0.0.0" + newline + "real_name");
            tc.addTeardown(@() pim('uninstall', 'real_name', '--force'))
            out = evalc("pim('install', '-u', dir_, '--force')");
            tc.verifySubstring(out, 'from version.txt')
            tc.verifySubstring(evalc('pim freeze'), 'real_name -u')
        end

        function localNameFallsBackToFolderName(tc)
            dir_ = tc.makeNamedPackage('fallback_pkg', "2.0.0.0");
            tc.addTeardown(@() pim('uninstall', 'fallback_pkg', '--force'))
            out = evalc("pim('install', '-u', dir_, '--force')");
            tc.verifySubstring(out, 'No name in version.txt')
            tc.verifySubstring(evalc('pim freeze'), 'fallback_pkg -u')
        end

        function freezeShowsVersionAndReadsBack(tc)
            dir_ = tc.makeNamedPackage('ver_pkg', "1.2.3.0");
            tc.addTeardown(@() pim('uninstall', 'ver_pkg', '--force'))
            evalc("pim('install', '-u', dir_, '--force')");
            out = evalc('pim freeze');
            tc.verifySubstring(out, '% 1.2.3.0')
            % the version comment must not break reading the file back
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            file = fullfile(tmp.Folder, 'req.txt');
            writelines(string(out), file)
            plan = evalc("pim('install', '-i', file, '--dry-run')");
            tc.verifySubstring(plan, 'ver_pkg')
            tc.verifyThat(plan, ~matlab.unittest.constraints.ContainsSubstring('% 1.2.3.0'))
        end

        function localWithoutVersionFileUsesFolderName(tc)
            dir_ = tc.makeNamedPackage('plain_pkg', "");
            tc.addTeardown(@() pim('uninstall', 'plain_pkg', '--force'))
            evalc("pim('install', '-u', dir_, '--force')");
            tc.verifySubstring(evalc('pim freeze'), 'plain_pkg -u')
        end

        function typedNameWinsButMismatchWarns(tc)
            dir_ = tc.makeNamedPackage('typed_pkg', "1.0" + newline + "real_typed");
            tc.addTeardown(@() pim('uninstall', 'typo_typed', '--force'))
            tc.verifyWarning(@() pim('install', 'typo_typed', '-u', dir_, '--force'), ...
                'pim:nameMismatch')
            tc.verifySubstring(evalc('pim freeze'), 'typo_typed -u')
        end

        function samePackageUnderTwoNamesWarns(tc)
            d1 = tc.makeNamedPackage('dup_one', "1.0" + newline + "shared_name");
            d2 = tc.makeNamedPackage('dup_two', "1.0" + newline + "shared_name");
            evalc("pim('install', '-u', d1, '--force')");
            tc.addTeardown(@() pim('uninstall', 'shared_name', '--force'))
            tc.addTeardown(@() pim('uninstall', 'dup_two', '--force'))
            tc.verifyWarning(@() pim('install', 'dup_two', '-u', d2, '--force'), ...
                'pim:duplicateName')
        end

        function nameFromGitUrl(tc)
            tc.addTeardown(@() pim('uninstall', 'mpm_test', '--force'))
            out = evalc("pim('install', '-u', tc.GitRepo, '-t', 'v1.0.0', '--force')");
            tc.verifySubstring(out, 'from the url')
            tc.verifyPackageFile('mpm_test', 'v1.0.0')
        end

        function remoteNameComesFromVersionFileAfterDownload(tc)
            % the repository is called weird_repo_name, but its version.txt says declared_in_repo
            repo = tc.makeNamedGitRepo('weird_repo_name.git', "1.0" + newline + "declared_in_repo");
            tc.addTeardown(@() pim('uninstall', 'declared_in_repo', '--force'))
            out = evalc("pim('install', '-u', repo, '--force')");
            tc.verifySubstring(out, 'from version.txt')
            tc.verifyPackageFile('declared_in_repo', 'declared_fn.m')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'weird_repo_name')))
            tc.verifyNotEmpty(which('declared_fn'))
            tc.verifySubstring(evalc('pim freeze'), 'declared_in_repo -u')
            tc.verifyNoStagingLeftovers()
        end

        function remoteNameFallsBackToUrlWithoutVersionName(tc)
            repo = tc.makeNamedGitRepo('plain_repo.git', "1.0");
            tc.addTeardown(@() pim('uninstall', 'plain_repo', '--force'))
            out = evalc("pim('install', '-u', repo, '--force')");
            tc.verifySubstring(out, 'No name in version.txt')
            tc.verifyPackageFile('plain_repo', 'declared_fn.m')
            tc.verifyNoStagingLeftovers()
        end

        function remoteClashIsCaughtAfterTheNameIsKnown(tc)
            repo = tc.makeNamedGitRepo('clash_repo.git', "1.0" + newline + "clash_declared");
            tc.addTeardown(@() pim('uninstall', 'clash_declared', '--force'))
            evalc("pim('install', '-u', repo, '--force')");
            % again, without --force: the old copy stays, nothing is left behind
            tc.commitFile(repo, 'newer.m')
            tc.verifyWarning(@() pim('install', '-u', repo), 'pim:folderExists')
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'clash_declared', 'newer.m'), 'file'), 0)
            tc.verifyPackageFile('clash_declared', 'declared_fn.m')
            tc.verifyNoStagingLeftovers()
            % with --force it is replaced
            evalc("pim('install', '-u', repo, '--force')");
            tc.verifyPackageFile('clash_declared', 'newer.m')
            tc.verifyNoStagingLeftovers()
        end

        function failedNamelessDownloadLeavesNothing(tc)
            missing = fullfile(tempname, 'nope_repo.git');
            tc.verifyWarning(@() pim('install', '-u', missing), 'pim:installFailed')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'nope_repo')))
            tc.verifyNoStagingLeftovers()
            tc.verifyThat(evalc('pim freeze'), matlab.unittest.constraints.ContainsSubstring('no packages installed', IgnoringCase=true))
        end

        function requirementsLineCanLeaveTheNameOut(tc)
            dir_ = tc.makeNamedPackage('req_noname', "1.0" + newline + "req_declared");
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            reqFile = fullfile(tmp.Folder, 'requirements.txt');
            writelines("-u """ + string(dir_) + """", reqFile)
            tc.addTeardown(@() pim('uninstall', 'req_declared', '--force'))
            evalc("pim('install', '-i', reqFile, '--approve')");
            tc.verifySubstring(evalc('pim freeze'), 'req_declared -u')
        end

        function namesIgnoreCase(tc)
            src = tc.makeLocalPackage('CaseName');
            tc.install('CaseName', '-u', src, '--copy');
            out = evalc("pim('install', 'casename', '-u', src, '--copy')");
            tc.verifySubstring(out, 'already installed')
        end

        function noNameAndNothingToTakeOneFromIsAnError(tc)
            tc.verifyError(@() pim('install', '-t', 'v1'), 'pim:noName')
            tc.verifyError(@() pim('uninstall', '-f'), 'pim:noName')
            % a folder name that can't be a package name needs a typed one
            dir_ = tc.makeNamedPackage('bad name (2)', "");
            tc.verifyError(@() pim('install', '-u', dir_), 'pim:noName')
        end
    end

    %% File Exchange is not supported
    methods (Test, TestTags = {'offline'})
        function fileExchangeUrlIsRejected(tc)
            tc.verifyError(@() pim('install', 'covidx', '-u', ...
                'https://www.mathworks.com/matlabcentral/fileexchange/76213-covidx'), ...
                'pim:fileExchangeUnsupported')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'covidx')))
        end

        function oldGithubFirstOptionIsGone(tc)
            tc.verifyError(@() pim('install', 'x', '--github-first'), 'pim:unknownArgument')
        end
    end

    methods (Test, TestTags = {'network'})
        function search(tc)
            out = evalc('pim search export_fig');
            tc.verifySubstring(out, 'Found url: https://api.github.com/repos/altmany/export_fig/zipball/')
        end
    end

    %% folders: used where they are, unless --copy
    methods (Test, TestTags = {'offline'})
        function folderIsUsedWhereItIsByDefault(tc)
            src = tc.makeLocalPackage('auto_inplace');
            tc.install('auto_inplace', '-u', src);
            p = tc.installedPackages();
            tc.verifyTrue(p.localInstall)
            tc.verifyTrue(p.noRmdirOnUninstall, 'pim must not delete the user''s folder')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'auto_inplace')), 'nothing was copied')
            tc.verifyNotEmpty(which('auto_inplace'))
        end

        function copyFlagCopiesTheFolder(tc)
            src = tc.makeLocalPackage('auto_copy');
            tc.install('auto_copy', '-u', src, '--copy');
            tc.verifyPackageFile('auto_copy', 'auto_copy.m')
            tc.verifyFalse(tc.installedPackages().noRmdirOnUninstall)
        end

        function oldLocalFlagsWarnAndAreIgnored(tc)
            src = tc.makeLocalPackage('old_flags');
            tc.addTeardown(@() pim('uninstall', 'old_flags', '--force'))
            tc.verifyWarning(@() pim('install', 'old_flags', '-u', src, '--local', '--force'), 'pim:deprecatedOption')
            tc.verifyWarning(@() pim('install', 'old_flags', '-u', src, '-e', '--force'), 'pim:deprecatedOption')
            tc.verifyWarning(@() pim('install', 'old_flags', '-u', src, '--use-local', '--force'), 'pim:deprecatedOption')
            % ignored: still used where it is, not copied
            tc.verifyTrue(tc.installedPackages().noRmdirOnUninstall)
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'old_flags')))
        end

        function gitFolderIsStillCloned(tc)
            tc.install('cloned', '-u', tc.GitRepo, '-t', 'v1.0.0');
            p = tc.installedPackages();
            tc.verifyFalse(p.localInstall)
            tc.verifyPackageFile('cloned', 'hello.m')
        end

        function copyNeedsAFolder(tc)
            tc.verifyError(@() pim('install', 'x', '-u', 'https://example.com/x.zip', '--copy'), ...
                'pim:copyNeedsFolder')
        end

        function missingFolderSaysSo(tc)
            tc.verifyWarning(@() pim('install', '-u', fullfile(tempname, 'nowhere')), 'pim:localNotFound')
            tc.verifyEmpty(tc.installedPackages())
        end

        function freezeWritesShortFormsForFolders(tc)
            tc.install('fz_inplace', '-u', tc.makeLocalPackage('fz_inplace'));
            tc.install('fz_copy', '-u', tc.makeLocalPackage('fz_copy'), '--copy');
            out = evalc('pim freeze');
            tc.verifyThat(out, ~matlab.unittest.constraints.ContainsSubstring('--local'))
            tc.verifyThat(out, ~matlab.unittest.constraints.ContainsSubstring('%'), 'no header comment on screen')
            tc.verifyTrue(any(contains(splitlines(string(out)), "fz_copy -u ") & contains(splitlines(string(out)), "--copy")))
        end
    end

    %% already installed
    methods (Test, TestTags = {'offline'})
        function installedAtSameTagIsLeftAlone(tc)
            tc.install('hello', '-t', 'v1.0.0', '-u', tc.GitRepo);
            out = evalc("pim('install', 'hello', '-t', 'v1.0.0', '-u', tc.GitRepo)");
            tc.verifySubstring(out, 'already installed')
            tc.verifySubstring(out, 'pim update hello')
        end

        function installedAtOtherTagWarns(tc)
            tc.install('hello', '-t', 'v1.0.0', '-u', tc.GitRepo);
            tc.verifyWarning(@() pim('install', 'hello', '-t', 'develop', '-u', tc.GitRepo), ...
                'pim:alreadyInstalled')
            % not replaced...
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'hello', 'v2.0.0'), 'file'), 0)
            % ...until --force
            pim('install', 'hello', '-t', 'develop', '-u', tc.GitRepo, '--force')
            tc.verifyPackageFile('hello', 'v2.0.0')
        end

        function failedReinstallKeepsOldCopy(tc)
            src = tc.makeLocalPackage('keep_me');
            tc.install('keep_me', '-u', src, '--copy');
            missing = fullfile(tempname, 'does_not_exist');
            tc.verifyWarning(@() pim('install', 'keep_me', '-u', missing, '--force'), ...
                'pim:installFailed')
            tc.verifyPackageFile('keep_me', 'keep_me.m')
            tc.verifyNotEmpty(which('keep_me'))
            tc.verifySubstring(evalc('pim freeze'), 'keep_me')
        end
    end

    %% update
    methods (Test, TestTags = {'offline'})
        function updateLocalCopy(tc)
            src = tc.makeLocalPackage('upd_copy');
            tc.install('upd_copy', '-u', src, '--copy');
            touch(fullfile(src, 'added_later.m'))
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'upd_copy', 'added_later.m'), 'file'), 0)
            pim('update', 'upd_copy')
            tc.verifyPackageFile('upd_copy', 'added_later.m')
        end

        function updateGitBranch(tc)
            repo = tc.makeGitRepo();
            tc.install('upd_git', '-t', 'develop', '-u', repo);
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'upd_git', 'v3.0.0'), 'file'), 0)
            tc.commitFile(repo, 'v3.0.0')
            pim('update', 'upd_git')
            tc.verifyPackageFile('upd_git', 'v3.0.0')
        end

        function updateAllKeepsEveryPackageListed(tc)
            srcA = tc.makeLocalPackage('upd_a');
            srcB = tc.makeLocalPackage('upd_b');
            tc.install('upd_a', '-u', srcA, '--copy');
            tc.install('upd_b', '-u', srcB, '--copy');
            touch(fullfile(srcA, 'new_a.m'))
            touch(fullfile(srcB, 'new_b.m'))
            pim('update')
            tc.verifyPackageFile('upd_a', 'new_a.m')
            tc.verifyPackageFile('upd_b', 'new_b.m')
            out = evalc('pim freeze');
            tc.verifySubstring(out, 'upd_a')
            tc.verifySubstring(out, 'upd_b')
        end

        function updateSkipsInPlaceInstalls(tc)
            src = tc.makeLocalPackage('upd_inplace');
            tc.install('upd_inplace', '-u', src);
            out = evalc("pim('update', 'upd_inplace')");
            tc.verifySubstring(out, 'nothing to update')
        end

        function updateUnknownPackage(tc)
            out = evalc("pim('update', 'not_installed_pkg')");
            tc.verifySubstring(out, 'No previous versions')
        end
    end

    %% uninstall / clear / --dry-run
    methods (Test, TestTags = {'offline'})
        function uninstallSaysWhatItRemoves(tc)
            copied = tc.makeLocalPackage('rm_copied');
            inplace = tc.makeLocalPackage('rm_inplace');
            tc.install('rm_copied', '-u', copied, '--copy');
            tc.install('rm_inplace', '-u', inplace);
            out = evalc("pim('uninstall', 'rm_copied', '--force')");
            tc.verifySubstring(out, 'will be removed')
            tc.verifySubstring(out, 'folder is deleted')
            out = evalc("pim('uninstall', 'rm_inplace', '--force')");
            tc.verifySubstring(out, 'folder is kept')
            tc.verifyTrue(isfolder(inplace))
        end

        function clearRemovesEverything(tc)
            tc.install('clr_a', '-u', tc.makeLocalPackage('clr_a'), '--copy');
            tc.install('clr_b', '-u', tc.makeLocalPackage('clr_b'), '--copy');
            out = evalc("pim('clear', '--force')");
            tc.verifySubstring(out, 'clr_a')
            tc.verifySubstring(out, 'clr_b')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'clr_a')))
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'clr_b')))
            tc.verifyEmpty(which('clr_a'))
            tc.verifyThat(evalc('pim freeze'), matlab.unittest.constraints.ContainsSubstring('no packages installed', IgnoringCase=true))
        end

        function dryRunInstallChangesNothing(tc)
            src = tc.makeLocalPackage('dry_install');
            out = evalc("pim('install', 'dry_install', '-u', src, '--copy', '--dry-run')");
            tc.verifySubstring(out, 'Would')
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'dry_install')))
            tc.verifyEmpty(which('dry_install'))
            tc.verifyThat(evalc('pim freeze'), matlab.unittest.constraints.ContainsSubstring('no packages installed', IgnoringCase=true))
        end

        function dryRunRequirementsFileChangesNothing(tc)
            src = tc.makeLocalPackage('dry_req');
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            reqFile = fullfile(tmp.Folder, 'requirements.txt');
            writelines("dry_req -u """ + string(src) + """ --copy", reqFile)
            evalc("pim('install', '-i', reqFile, '--dry-run')");
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'dry_req')))
            tc.verifyEmpty(which('dry_req'))
        end

        function dryRunUninstallUpdateClearChangeNothing(tc)
            src = tc.makeLocalPackage('dry_keep');
            tc.install('dry_keep', '-u', src, '--copy');
            touch(fullfile(src, 'would_be_new.m'))

            out = evalc("pim('uninstall', 'dry_keep', '--dry-run')");
            tc.verifySubstring(out, 'dry_keep')
            out = evalc("pim('clear', '--dry-run')");
            tc.verifySubstring(out, 'dry_keep')
            out = evalc("pim('update', 'dry_keep', '--dry-run')");
            tc.verifySubstring(out, 'Would update')
            out = evalc("pim('init', '--dry-run')");
            tc.verifySubstring(out, 'Would add to path')

            tc.verifyPackageFile('dry_keep', 'dry_keep.m')
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dry_keep', 'would_be_new.m'), 'file'), 0)
            tc.verifyNotEmpty(which('dry_keep'))
            tc.verifySubstring(evalc('pim freeze'), 'dry_keep')
        end
    end

    %% freeze <-> requirements file
    methods (Test, TestTags = {'offline'})
        function freezeCanBeReadBack(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            spaced = fullfile(tmp.Folder, 'a folder with spaces');
            mkdir(fullfile(spaced, 'rt_copy'))
            touch(fullfile(spaced, 'rt_copy', 'rt_copy.m'))
            inplace = tc.makeLocalPackage('rt_inplace');
            tc.install('rt_copy', '-u', fullfile(spaced, 'rt_copy'), '--copy');
            tc.install('rt_inplace', '-u', inplace);
            tc.install('rt_git', '-t', 'v1.0.0', '-u', tc.GitRepo);
            before = tc.installedPackages();
            tc.assertNumElements(before, 3)

            reqFile = fullfile(tmp.Folder, 'requirements.txt');
            evalc("pim('freeze', '-o', reqFile)");
            lines = readlines(reqFile);
            tc.verifyTrue(any(startsWith(lines, "% ")), 'header comment')
            tc.verifyTrue(any(contains(lines, "rt_copy -u """)), 'path with spaces is quoted')
            tc.verifyTrue(any(contains(lines, "rt_inplace -u ") & ~contains(lines, "--copy")))
            tc.verifyTrue(any(contains(lines, "rt_git -u ") & contains(lines, "-t v1.0.0")))

            % remove everything, then install it all again from the file
            pim('clear', '--force')
            tc.assertEmpty(tc.installedPackages())
            tc.assertEmpty(which('rt_copy'))
            evalc("pim('install', '-i', reqFile, '--approve')");

            tc.verifyEqual(tc.installedPackages(), before)
            tc.verifyNotEmpty(which('rt_copy'))
            tc.verifyNotEmpty(which('rt_inplace'))
            tc.verifyNotEmpty(which('hello')) % the git repo's function
            tc.verifyPackageFile('rt_git', 'v1.0.0')
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'rt_git', 'v2.0.0'), 'file'), 0, ...
                'tag from the requirements file was used')
        end

        function freezeWithNothingInstalled(tc)
            out = evalc('pim freeze');
            tc.verifyThat(out, matlab.unittest.constraints.ContainsSubstring('no packages installed', IgnoringCase=true))
            tc.verifyTrue(startsWith(strtrim(out), '%'), 'every line is a comment')
        end

        function approveSkipsTheQuestion(tc)
            src = tc.makeLocalPackage('approved');
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            reqFile = fullfile(tmp.Folder, 'requirements.txt');
            writelines("approved -u """ + string(src) + """ --copy", reqFile)
            tc.addTeardown(@() pim('uninstall', 'approved', '--force'))
            evalc("pim('install', '-i', reqFile, '--approve')"); % would error waiting for input otherwise
            tc.verifyNotEmpty(which('approved'))
        end
    end

    %% uninstall / freeze / requirements file
    methods (Test, TestTags = {'network'})
        function uninstall(tc)
            pim('install', 'matlab2tikz', '-t', '0.4.7', '--force')
            dir_ = fullfile(tc.PkgDir, 'matlab2tikz');
            tc.assertTrue(isfolder(dir_), 'package was not installed')
            tc.assertNotEmpty(which('matlab2tikz'))
            pim('uninstall', 'matlab2tikz', '--force')
            tc.verifyFalse(isfolder(dir_))
            tc.verifyEmpty(which('matlab2tikz'))
        end

        function freeze(tc)
            tc.install('matlab2tikz', '-t', 'ca56d9f');
            out = evalc('pim freeze');
            tc.verifySubstring(out, 'matlab2tikz -u ')
            tc.verifySubstring(out, '-t ca56d9f')
        end

        function requirementsFile(tc)
            tc.addTeardown(@() cellfun(@(n) pim('uninstall', n, '--force'), ...
                {'export_fig', 'matlab2tikz'}))
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            reqFile = fullfile(tmp.Folder, 'requirements.txt');
            writelines(["% comment lines and blank lines are ignored"
                        ""
                        "export_fig"
                        "matlab2tikz -t 0.4.7"], reqFile)
            pim('install', '--approve', '--force', '-i', reqFile)
            tc.verifyNotEmpty(which('export_fig'))
            tc.verifyNotEmpty(which('matlab2tikz'))
        end
    end

    methods (Access = private)
        function url = m2tUrl(~)
            url = 'https://github.com/matlab2tikz/matlab2tikz.git';
        end

        function install(tc, name, varargin)
            % install a package and make sure it is uninstalled afterwards
            tc.addTeardown(@() pim('uninstall', name, '--force'))
            pim('install', name, varargin{:}, '--force')
            if any(contains(string(varargin), 'github', 'IgnoreCase', true)) ...
                    || ~any(strcmp(varargin, '-u'))
                pause(tc.RateLimit) % stay inside the GitHub search rate limit
            end
        end

        function verifyPackageFile(tc, pkg, relPath)
            tc.verifyEqual(exist(fullfile(tc.PkgDir, pkg, relPath), 'file'), 2, ...
                sprintf('%s not found in package %s', relPath, pkg))
        end

        function dir_ = makeLocalPackage(tc, name)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            dir_ = fullfile(tmp.Folder, name);
            mkdir(dir_)
            touch(fullfile(dir_, [name '.m']))
        end

        function dir_ = makeNamedPackage(tc, folderName, versionText)
            % a folder called folderName with one .m file and, unless versionText is "",
            % a version.txt containing versionText
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            dir_ = fullfile(tmp.Folder, folderName);
            mkdir(dir_)
            touch(fullfile(dir_, 'inside.m'))
            if versionText ~= ""
                writelines(versionText, fullfile(dir_, 'version.txt'))
            end
        end

        function repo = makeNamedGitRepo(tc, folderName, versionText)
            % a git repo in a folder called folderName, holding declared_fn.m and a
            % version.txt containing versionText
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            repo = fullfile(tmp.Folder, folderName);
            mkdir(repo)
            tc.assertEqual(system([gitCmd(repo) 'init -q']), 0)
            writelines(versionText, fullfile(repo, 'version.txt'))
            tc.commitFile(repo, 'declared_fn.m')
        end

        function verifyNoStagingLeftovers(tc)
            tc.verifyEmpty(dir(fullfile(tc.PkgDir, '.pim-staging-*')), 'staging folder was cleaned up')
        end

        function repo = makeGitRepo(tc)
            % tagged v1.0.0 (hello.m + v1.0.0), branch develop adds v2.0.0
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            repo = fullfile(tmp.Folder, 'mpm_test.git');
            mkdir(repo)
            touch(fullfile(repo, 'hello.m'))
            touch(fullfile(repo, 'v1.0.0'))
            tc.assertEqual(system([gitCmd(repo) 'init -q']), 0)
            tc.assertEqual(system([gitCmd(repo) 'add .']), 0)
            tc.assertEqual(system([gitCmd(repo) 'commit -q -m v1']), 0)
            tc.assertEqual(system([gitCmd(repo) 'tag v1.0.0']), 0)
            tc.assertEqual(system([gitCmd(repo) 'checkout -q -b develop']), 0)
            tc.commitFile(repo, 'v2.0.0')
        end

        function commitFile(tc, repo, name)
            % add an empty file to the current branch of repo and commit it
            touch(fullfile(repo, name))
            tc.assertEqual(system([gitCmd(repo) 'add .']), 0)
            tc.assertEqual(system([gitCmd(repo) 'commit -q -m ' name]), 0)
        end

        function pkgs = installedPackages(~)
            % what pim has recorded, in a form that can be compared
            group = pimutil.prefGroup();
            pkgs = struct('name', {}, 'url', {}, 'releaseTag', {}, 'installDir', {}, ...
                'localInstall', {}, 'noRmdirOnUninstall', {});
            if ~ispref(group, 'meta')
                return
            end
            stored = getpref(group, 'meta');
            for ii = 1:numel(stored)
                p = stored(ii);
                pkgs(end+1) = struct('name', p.name, 'url', p.url, 'releaseTag', p.releaseTag, ...
                    'installDir', p.installDir, 'localInstall', p.localInstall, ...
                    'noRmdirOnUninstall', p.noRmdirOnUninstall); %#ok<AGROW>
            end
            [~, order] = sort(string({pkgs.name}));
            pkgs = pkgs(order);
        end
    end
end

function cmd = gitCmd(repo)
cmd = ['git -C "' repo '" -c user.name=test -c user.email=test@example.com '];
end

function touch(file)
    fid = fopen(file, 'w');
    fclose(fid);
end

function removeFromPath(folder)
% rmpath without MATLAB's warning when the folder is not on the path
if any(strcmp(strsplit(path, pathsep), folder))
    rmpath(folder)
end
end
