classdef VersionTest < matlab.unittest.TestCase
    % pim can say which version it is.

    methods (TestClassSetup)
        function setupPaths(tc)
            repoDir = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(repoDir, 'tbx')));
            tc.applyFixture(SandboxFixture);
        end
    end

    methods (Test, TestTags = {'offline'})
        function versionActionPrintsTheVersion(tc)
            repoDir = fileparts(fileparts(mfilename('fullpath')));
            expected = pimutil.readVersionFile(repoDir).version;
            tc.assertNotEqual(expected, "")
            tc.verifyEqual(strtrim(string(evalc('pim version'))), "pim " + expected)
            tc.verifyEqual(strtrim(string(evalc('pim --version'))), "pim " + expected)
        end

        function plainPimShowsTheVersionAndTheUsage(tc)
            out = evalc('pim');
            tc.verifyTrue(startsWith(out, "pim " + pimutil.pimVersion()))
            tc.verifySubstring(out, 'ACTION can be any of the following')
            tc.verifySubstring(out, 'version')
        end

        function versionComesFromThePackageManifestWhenInstalled(tc)
            % a packaged toolbox has resources/mpackage.json next to its code
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            repoDir = fileparts(fileparts(mfilename('fullpath')));
            copyfile(fullfile(repoDir, 'tbx'), tmp.Folder)
            mkdir(fullfile(tmp.Folder, 'resources'))
            writelines('{"name":"pim","version":"9.8.7"}', fullfile(tmp.Folder, 'resources', 'mpackage.json'))
            here = pwd;
            cleanup = onCleanup(@() cd(here));
            cd(tmp.Folder) % the copy's +pimutil is found first from here
            tc.verifyEqual(pimutil.pimVersion(), "9.8.7")
        end
    end
end
