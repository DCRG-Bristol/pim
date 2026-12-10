classdef MetadataTest < matlab.unittest.TestCase
    % Tests for how pim stores its package list in MATLAB preferences,
    % including upgrading from the old format (PimPackage objects).
    % Uses a throw-away preference group; the real one is never touched.

    properties
        Group
    end

    methods (TestMethodSetup)
        function setup(tc)
            tbx = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'tbx');
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(tbx));
            fx = SandboxFixture;
            tc.applyFixture(fx);
            tc.Group = char(fx.Group);
        end
    end

    methods (Test, TestTags = {'offline'})
        function storesStructsNotObjects(tc)
            src = tc.localPackage('metapkg');
            pim('install', 'metapkg', '-u', src, '--local', '-e', '--force')
            tc.verifyClass(getpref(tc.Group, 'meta'), 'struct')
            out = evalc('pim freeze');
            tc.verifySubstring(out, 'metapkg')
            pim('uninstall', 'metapkg', '--force')
            tc.verifyEmpty(getpref(tc.Group, 'meta'))
        end

        function upgradesOldObjectFormat(tc)
            src = tc.localPackage('oldpkg');
            old = PimPackage();
            old.name = "oldpkg";
            old.installDir = src;
            old.mdir = "";
            old.downloadDate = datestr(now); %#ok<DATST> old releases stored a char date
            setpref(tc.Group, 'meta', old)
            tc.assertClass(getpref(tc.Group, 'meta'), 'PimPackage')

            out = evalc('pim freeze');
            tc.verifySubstring(out, 'oldpkg')
            % converted to structs, original list kept as a backup
            tc.verifyClass(getpref(tc.Group, 'meta'), 'struct')
            tc.verifyTrue(ispref(tc.Group, 'meta_backup'))
            backup = getpref(tc.Group, 'meta_backup');
            tc.verifyEqual(string(backup.name), "oldpkg")

            % a second freeze keeps working and keeps the first backup
            out = evalc('pim freeze');
            tc.verifySubstring(out, 'oldpkg')
        end

        function unreadableListStopsInsteadOfWiping(tc)
            setpref(tc.Group, 'meta', 42)
            src = tc.localPackage('newpkg');
            tc.verifyError(@() pim('install', 'newpkg', '-u', src, '--local', '-e', '--force'), ...
                'pim:metadataUnreadable')
            % the stored value must be left alone
            tc.verifyEqual(getpref(tc.Group, 'meta'), 42)
        end
    end

    methods (Access = private)
        function dir_ = localPackage(tc, name)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            dir_ = fullfile(tmp.Folder, name);
            mkdir(dir_)
            fclose(fopen(fullfile(dir_, [name '.m']), 'w'));
        end
    end
end
