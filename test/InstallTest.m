classdef InstallTest < matlab.unittest.TestCase
    % Tests for pim install / uninstall / freeze / search.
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
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.GitRepo = fullfile(tmp.Folder, 'mpm_test.git');
            mkdir(tc.GitRepo)
            git = ['git -C "' tc.GitRepo '" -c user.name=test -c user.email=test@example.com '];
            touch(fullfile(tc.GitRepo, 'hello.m'))
            touch(fullfile(tc.GitRepo, 'v1.0.0'))
            tc.assertEqual(system([git 'init -q']), 0)
            tc.assertEqual(system([git 'add .']), 0)
            tc.assertEqual(system([git 'commit -q -m v1']), 0)
            tc.assertEqual(system([git 'tag v1.0.0']), 0)
            tc.assertEqual(system([git 'checkout -q -b develop']), 0)
            touch(fullfile(tc.GitRepo, 'v2.0.0'))
            tc.assertEqual(system([git 'add .']), 0)
            tc.assertEqual(system([git 'commit -q -m v2']), 0)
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
            tc.install('localpkg_copy', '-u', src, '--local');
            tc.verifyPackageFile('localpkg_copy', 'localpkg_copy.m')
            tc.verifyNotEmpty(which('localpkg_copy'))
        end

        function localUseInPlace(tc)
            src = tc.makeLocalPackage('localpkg_inplace');
            tc.install('localpkg_inplace', '-u', src, '--local', '-e');
            tc.verifyNotEmpty(which('localpkg_inplace'))
            % -e must not copy anything, and uninstall must keep the source
            tc.verifyFalse(isfolder(fullfile(tc.PkgDir, 'localpkg_inplace')))
            pim('uninstall', 'localpkg_inplace', '--force')
            tc.verifyTrue(isfolder(src))
        end
    end

    %% File Exchange
    methods (Test, TestTags = {'network'})
        function fileExchange(tc)
            tc.install('covidx', '-u', ...
                'https://www.mathworks.com/matlabcentral/fileexchange/76213-covidx');
            tc.verifyPackageFile('covidx', 'covidx.m')
            tc.verifyNotEmpty(which('covidx'))
        end

        function search(tc)
            out = evalc('pim search export_fig');
            tc.verifySubstring(out, ...
                'Found url: https://www.mathworks.com/matlabcentral/fileexchange/23629-export_fig?download=true')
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
            tc.verifySubstring(out, 'matlab2tikz==ca56d9f')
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
    end
end

function touch(file)
    fid = fopen(file, 'w');
    fclose(fid);
end
