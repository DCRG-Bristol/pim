classdef SandboxFixture < matlab.unittest.fixtures.Fixture
    % Points pim at a throw-away preference group and install folder for the
    % duration of a test, so tests never read or change the user's real pim
    % package list or installed packages.

    properties (SetAccess = private)
        Group string
        InstallDir string
    end

    methods
        function setup(f)
            f.Group = "pim_test_" + string(randi(1e9));
            f.InstallDir = string(tempname);
            prevGroup = getenv('PIM_PREF_GROUP');
            prevDir = getenv('PIM_INSTALL_DIR');
            setenv('PIM_PREF_GROUP', char(f.Group))
            setenv('PIM_INSTALL_DIR', char(f.InstallDir))
            f.addTeardown(@restore, f.Group, f.InstallDir, prevGroup, prevDir)
        end
    end

    methods (Access = protected)
        function tf = isCompatible(~, ~)
            tf = true;
        end
    end
end

function restore(group, installDir, prevGroup, prevDir)
    if ispref(group)
        rmpref(group)
    end
    if isfolder(installDir)
        rmdir(installDir, 's')
    end
    setenv('PIM_PREF_GROUP', prevGroup)
    setenv('PIM_INSTALL_DIR', prevDir)
end
