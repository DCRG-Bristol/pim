classdef VersionFileTest < matlab.unittest.TestCase
    % version.txt has the version on line 1 and, optionally, the package's
    % name on line 2 (so readers that only take the first line keep working),
    % and pim guesses a name from a folder or url when none is given.

    methods (TestMethodSetup)
        function setup(tc)
            tbx = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'tbx');
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tbx));
        end
    end

    methods (Test, TestTags = {'offline'})
        function versionOnly(tc)
            info = tc.read(sprintf('0.1.0.8'));
            tc.verifyEqual(info.version, "0.1.0.8")
            tc.verifyEqual(info.name, "")
        end

        function versionAndName(tc)
            info = tc.read(sprintf('0.1.0.8\nbaff\n'));
            tc.verifyEqual(info.version, "0.1.0.8")
            tc.verifyEqual(info.name, "baff")
        end

        function windowsLineEndingsBomAndBlankLines(tc)
            bom = char([239 187 191]);
            info = tc.read([bom sprintf('1.2.3\r\nbaff\r\n\r\n  \r\n')]);
            tc.verifyEqual(info.version, "1.2.3")
            tc.verifyEqual(info.name, "baff")
        end

        function missingFile(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            info = pimutil.readVersionFile(tmp.Folder);
            tc.verifyEqual(info.version, "")
            tc.verifyEqual(info.name, "")
        end

        function firstLineMustBeAVersion(tc)
            % a name on line 1 is not supported: it would break readers of line 1
            for text = ["baff" + newline + "0.1.0.8", "Version" + newline + "1.0", "release notes"]
                info = tc.read(char(text));
                tc.verifyEqual(info.version, "", char(text))
                tc.verifyEqual(info.name, "", char(text))
            end
        end

        function extraLinesGiveNoName(tc)
            info = tc.read(sprintf('1.0\nbaff\nsome notes\n'));
            tc.verifyEqual(info.version, "1.0")
            tc.verifyEqual(info.name, "")
        end

        function onlyOneWordNamesAreAccepted(tc)
            for name = ["my package", "dcrg-bristol/baff", "1abc", "a b", "-x"]
                info = tc.read(char("1.0" + newline + name));
                tc.verifyEqual(info.version, "1.0")
                tc.verifyEqual(info.name, "", char(name))
            end
            for name = ["baff", "Baff2", "my_pkg", "my-pkg", "my.pkg"]
                info = tc.read(char("1.0" + newline + name));
                tc.verifyEqual(info.name, name)
            end
        end

        function nameFromLocalFolder(tc)
            tc.verifyEqual(pimutil.nameFromSource("C:\git\baff", true), "baff")
            tc.verifyEqual(pimutil.nameFromSource("C:\git\baff\", true), "baff")
            tc.verifyEqual(pimutil.nameFromSource("/home/me/baff", true), "baff")
            tc.verifyEqual(pimutil.nameFromSource("C:\", true), "", 'drive root has no name')
            tc.verifyEqual(pimutil.nameFromSource("C:\git\baff (2)", true), "", 'spaces are not allowed')
        end

        function nameFromUrl(tc)
            tc.verifyEqual(pimutil.nameFromSource("https://github.com/dcrg-bristol/baff.git", false), "baff")
            tc.verifyEqual(pimutil.nameFromSource("https://github.com/dcrg-bristol/baff", false), "baff")
            tc.verifyEqual(pimutil.nameFromSource("git@github.com:dcrg-bristol/baff.git", false), "baff")
            tc.verifyEqual(pimutil.nameFromSource( ...
                "https://api.github.com/repos/dcrg-bristol/baff/zipball/v1.0", false), "baff")
            tc.verifyEqual(pimutil.nameFromSource("https://example.com/files/my_pkg.zip?dl=1", false), "my_pkg")
            tc.verifyEqual(pimutil.nameFromSource("C:\temp\mpm_test.git", false), "mpm_test")
        end
    end

    methods (Access = private)
        function info = read(tc, text)
            % write TEXT (exactly, no newline added) to version.txt in a new folder and read it
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            fid = fopen(fullfile(tmp.Folder, 'version.txt'), 'w');
            fwrite(fid, uint8(text));
            fclose(fid);
            info = pimutil.readVersionFile(tmp.Folder);
        end
    end
end
