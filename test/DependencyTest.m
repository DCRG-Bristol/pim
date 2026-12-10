classdef DependencyTest < matlab.unittest.TestCase
    % Tests for package dependencies (a package's requirements.txt), the
    % version helpers, and the version pim remembers for each package.
    %
    % All offline: packages come from local folders and local git repos.

    properties
        PkgDir
    end

    methods (TestClassSetup)
        function setupPaths(tc)
            repoDir = fileparts(fileparts(mfilename('fullpath')));
            sandbox = SandboxFixture; % never touch the user's real packages or package list
            tc.applyFixture(sandbox);
            tc.PkgDir = char(sandbox.InstallDir);
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(repoDir, 'tbx')));
        end
    end

    methods (TestMethodTeardown)
        function clearPackages(~)
            quiet('clear', '--force');
        end
    end

    %% version and name helpers
    methods (Test, TestTags = {'offline'})
        function versionsCompareAsNumbers(tc)
            tc.verifyEqual(pimutil.compareVersions("1.10", "1.9"), 1)
            tc.verifyEqual(pimutil.compareVersions("1.2", "1.2.0.0"), 0)
            tc.verifyEqual(pimutil.compareVersions("0.9.9", "1.0"), -1)
            tc.verifyEqual(pimutil.compareVersions("2", "1.99.99"), 1)
            tc.verifyTrue(isnan(pimutil.compareVersions("v1.2", "1.0")))
            tc.verifyTrue(isnan(pimutil.compareVersions("1.0", "")))
        end

        function isVersionAcceptsDottedNumbers(tc)
            tc.verifyTrue(pimutil.isVersion("0.1.0.8"))
            tc.verifyTrue(pimutil.isVersion("3"))
            tc.verifyFalse(pimutil.isVersion("1.2-beta"))
            tc.verifyFalse(pimutil.isVersion("1..2"))
            tc.verifyFalse(pimutil.isVersion(""))
        end

        function namesIgnoreCaseAndOwner(tc)
            tc.verifyTrue(pimutil.sameName("dcrg-bristol/Baff", "baff"))
            tc.verifyTrue(pimutil.sameName("baff", "BAFF"))
            tc.verifyFalse(pimutil.sameName("baff", "baffle"))
            tc.verifyFalse(pimutil.sameName("baff", ""))
            tc.verifyEqual(pimutil.baseName("owner/repo"), "repo")
        end
    end

    %% installing what is needed
    methods (Test, TestTags = {'offline'})
        function missingDependencyIsInstalled(tc)
            dep = tc.makeRepo('dep_one', "1.2.0" + newline + "dep_one", "");
            parent = tc.makePackage('parent_pkg', "1.0", ...
                "dep_one>=1.0 -u """ + dep + """");
            out = quiet('install', 'parent_pkg', '-u', parent, '--copy');
            tc.verifySubstring(out, 'Installing ''dep_one'', needed by ''parent_pkg''')
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dep_one', 'dep_one_fn.m'), 'file'), 2)
            tc.verifySubstring(evalc('pim freeze'), 'dep_one -u')
            tc.verifyNotEmpty(which('dep_one_fn'))
        end

        function nestedDependenciesAreInstalled(tc)
            c = tc.makeRepo('dep_c', "1.0", "");
            b = tc.makeRepo('dep_b', "1.0", "dep_c -u """ + c + """");
            a = tc.makePackage('pkg_a', "1.0", "dep_b -u """ + b + """");
            quiet('install', 'pkg_a', '-u', a, '--copy');
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dep_b', 'dep_b_fn.m'), 'file'), 2)
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dep_c', 'dep_c_fn.m'), 'file'), 2)
        end

        function circularDependencyStops(tc)
            % pkg_a needs dep_b, which needs pkg_a (already installed, so not fetched again)
            b = tc.makeRepo('dep_b', "1.0", "pkg_a");
            a = tc.makePackage('pkg_a', "1.0", "dep_b -u """ + b + """");
            tc.verifyWarningFree(@() quiet('install', 'pkg_a', '-u', a, '--copy'))
            tc.verifyEqual(numel(tc.installedNames()), 2)
        end

        function installedDependencyIsNotFetched(tc)
            dep = tc.makePackage('dep_one', "2.0", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            % the url would fail if it were used
            missing = fullfile(tempname, 'nothing.git');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one>=1.0 -u """ + missing + """");
            tc.verifyWarningFree(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'))
            tc.verifyEqual(sort(tc.installedNames()), ["dep_one" "parent_pkg"])
        end

        function dependencyCanBeFoundByDeclaredNameAndOwner(tc)
            % installed as 'mine', but its version.txt calls it matlab_utils
            dep = tc.makePackage('some_folder', "1.0" + newline + "matlab_utils", "");
            tc.verifyWarning(@() quiet('install', 'mine', '-u', dep), 'pim:nameMismatch')
            missing = fullfile(tempname, 'nothing.git');
            parent = tc.makePackage('parent_pkg', "1.0", ...
                "some-owner/matlab_utils -u """ + missing + """");
            tc.verifyWarningFree(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'))
            tc.verifyEqual(sort(tc.installedNames()), ["mine" "parent_pkg"])
        end

        function ownerNameBecomesGitHubUrl(tc)
            deps = readDependenciesOf(tc.makePackage('p', "1.0", "some-owner/utils>=1.0 -t v2"));
            tc.verifyEqual(deps.name, "utils")
            tc.verifyEqual(deps.minVersion, "1.0")
            tc.verifyEqual(deps.tag, "v2")
            tc.verifyEqual(string(deps.args), ["-u" "https://github.com/some-owner/utils.git" "-t" "v2"])
        end

        function failedDependencyWarnsAndKeepsParent(tc)
            missing = fullfile(tempname, 'nothing.git');
            parent = tc.makePackage('parent_pkg', "1.0", "ghost_pkg -u """ + missing + """");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), ...
                'pim:dependencyFailed')
            tc.verifyEqual(tc.installedNames(), "parent_pkg")
        end

        function dependencyCannotPointAtAFolder(tc)
            folder = tc.makePackage('some_dir', "1.0", "");
            parent = tc.makePackage('parent_pkg', "1.0", "some_dir -u """ + folder + """");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent), 'pim:dependencyFailed')
            tc.verifyEqual(tc.installedNames(), "parent_pkg")
        end

        function dryRunListsDependenciesOfLocalPackage(tc)
            dep = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one" + newline + "dep_two -u https://example.invalid/x.git");
            out = quiet('install', 'parent_pkg', '-u', parent, '--copy', '--dry-run');
            tc.verifySubstring(out, 'Needs ''dep_one'', which is already installed')
            tc.verifySubstring(out, 'Would also install ''dep_two''')
            tc.verifyEqual(tc.installedNames(), "dep_one")
        end

        function unreadableLinesAreSkippedWithOneWarning(tc)
            % e.g. a Python requirements.txt in a repository that has nothing to do with pim
            parent = tc.makePackage('parent_pkg', "1.0", "numpy==1.2.3" + newline + "pandas>1" + newline + "# a comment");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:badRequirements')
            tc.verifyEqual(tc.installedNames(), "parent_pkg")
        end

        function optionsThatChangeTheInstallAreNotAllowed(tc)
            missing = fullfile(tempname, 'x');
            parent = tc.makePackage('parent_pkg', "1.0", ...
                "evil -u """ + missing + """ --local -e" + newline + "evil2 -d C:\somewhere" + newline + "evil3 --force");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:badRequirements')
            tc.verifyEqual(tc.installedNames(), "parent_pkg")
        end
    end

    %% versions
    methods (Test, TestTags = {'offline'})
        function tooOldVersionWarnsAndKeepsBoth(tc)
            dep = tc.makePackage('dep_one', "0.5", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one>=1.0");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:dependencyTooOld')
            tc.verifyEqual(sort(tc.installedNames()), ["dep_one" "parent_pkg"])
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dep_one', 'dep_one_fn.m'), 'file'), 2) % not replaced
        end

        function exactAndNewerVersionsAreFine(tc)
            dep = tc.makePackage('dep_one', "1.10", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one>=1.9" + newline + "dep_one >= 1.10.0.0");
            tc.verifyWarningFree(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'))
        end

        function missingVersionCannotBeChecked(tc)
            dep = tc.makePackage('dep_one', "", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one>=1.0");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:dependencyNoVersion')
        end

        function differentTagWarnsButKeepsInstalledCopy(tc)
            repo = tc.makeRepo('dep_one', "1.0", "");
            tc.git(repo, 'tag v1.0.0')
            tc.git(repo, 'checkout -q -b develop')
            tc.addFile(repo, 'newer.m')
            quiet('install', 'dep_one', '-u', repo, '-t', 'v1.0.0');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one -u """ + repo + """ -t develop");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:dependencyTag')
            tc.verifyEqual(exist(fullfile(tc.PkgDir, 'dep_one', 'newer.m'), 'file'), 0)
        end

        function localInPlaceCopyIgnoresTag(tc)
            dep = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', dep);
            missing = fullfile(tempname, 'nothing.git');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one -u """ + missing + """ -t v9");
            tc.verifyWarningFree(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'))
            tc.verifyTrue(isfolder(dep)) % still the user's folder
        end

        function versionIsRemembered(tc)
            src = tc.makePackage('dep_one', "3.1.4", "");
            quiet('install', 'dep_one', '-u', src, '--copy');
            out = quiet('install', 'dep_one', '-u', src, '--copy');
            tc.verifySubstring(out, 'version 3.1.4')
            tc.verifySubstring(quiet('uninstall', 'dep_one', '--dry-run'), '(version 3.1.4)')
        end

        function inPlaceVersionIsReadAgain(tc)
            src = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', src);
            writelines("2.5", fullfile(src, 'version.txt'))
            tc.verifySubstring(quiet('uninstall', 'dep_one', '--dry-run'), '(version 2.5)')
        end
    end

    %% init and uninstall
    methods (Test, TestTags = {'offline'})
        function initWarnsAboutMissingDependency(tc)
            dep = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one");
            quiet('install', 'parent_pkg', '-u', parent, '--copy');
            tc.verifyWarningFree(@() quiet('init'))
            quiet('uninstall', 'dep_one', '--force');
            tc.verifyWarning(@() quiet('init'), 'pim:missingDependency')
        end

        function initWarnsAboutOldVersion(tc)
            dep = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', dep);
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one>=2.0");
            tc.verifyWarning(@() quiet('install', 'parent_pkg', '-u', parent, '--copy'), 'pim:dependencyTooOld')
            writelines("2.1", fullfile(dep, 'version.txt')) % the in-place copy is updated by its owner
            tc.verifyWarningFree(@() quiet('init'))
        end

        function uninstallSaysWhatNeedsThePackage(tc)
            dep = tc.makePackage('dep_one', "1.0", "");
            quiet('install', 'dep_one', '-u', dep, '--copy');
            parent = tc.makePackage('parent_pkg', "1.0", "dep_one");
            quiet('install', 'parent_pkg', '-u', parent, '--copy');
            out = quiet('uninstall', 'dep_one', '--dry-run');
            tc.verifySubstring(out, 'Note: ''parent_pkg'' needs ''dep_one''')
            % removing both together needs no note
            out = quiet('clear', '--dry-run');
            tc.verifyEmpty(strfind(out, 'Note:'))
        end
    end

    methods (Access = private)
        function folder = makePackage(tc, name, versionText, requirements)
            % a package folder with <name>_fn.m, a version.txt holding versionText
            % and a requirements.txt holding requirements (each left out if "")
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            folder = fullfile(tmp.Folder, name);
            mkdir(folder)
            writelines("", fullfile(folder, name + "_fn.m"))
            if versionText ~= ""
                writelines(versionText, fullfile(folder, 'version.txt'))
            end
            if requirements ~= ""
                writelines(requirements, fullfile(folder, 'requirements.txt'))
            end
            folder = string(folder);
        end

        function repo = makeRepo(tc, name, versionText, requirements)
            % a git repository <name>.git holding what makePackage makes
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            repo = fullfile(tmp.Folder, name + ".git");
            mkdir(repo)
            writelines("", fullfile(repo, name + "_fn.m"))
            if versionText ~= ""
                writelines(versionText, fullfile(repo, 'version.txt'))
            end
            if requirements ~= ""
                writelines(requirements, fullfile(repo, 'requirements.txt'))
            end
            repo = string(repo);
            tc.git(repo, 'init -q')
            tc.git(repo, 'add .')
            tc.git(repo, 'commit -q -m first')
        end

        function git(tc, repo, args)
            cmd = "git -C """ + repo + """ -c user.name=test -c user.email=test@example.com " + args;
            tc.assertEqual(system(cmd), 0, cmd)
        end

        function addFile(tc, repo, name)
            writelines("", fullfile(repo, name))
            tc.git(repo, 'add .')
            tc.git(repo, "commit -q -m " + name)
        end

        function names = installedNames(~)
            group = pimutil.prefGroup();
            names = strings(0);
            if ispref(group, 'meta')
                stored = getpref(group, 'meta');
                names = string({stored.name});
            end
        end
    end
end

function deps = readDependenciesOf(folder)
% readDependencies is private to pim.m's folder: run it from there
here = pwd;
cleanup = onCleanup(@() cd(here));
cd(fullfile(fileparts(which('pim')), 'private'))
deps = readDependencies(char(folder));
end

function out = quiet(varargin)
% run pim and return what it printed (works inside anonymous functions,
% where evalc can't see the caller's variables)
out = evalc('pim(varargin{:})');
end
