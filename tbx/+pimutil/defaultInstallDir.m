function dir_ = defaultInstallDir()
% Where pim installs packages by default: a hidden per-user folder outside
% the toolbox (so upgrading or removing pim never deletes your packages).
%   Windows:      %LOCALAPPDATA%\pim\packages   (AppData is hidden)
%   macOS/Linux:  ~/.pim/packages
% Set the PIM_INSTALL_DIR environment variable to use somewhere else
% (the tests do this). Use -d <dir> to override it for a single command.
    dir_ = getenv('PIM_INSTALL_DIR');
    if ~isempty(dir_)
        return;
    end
    if ispc
        base = getenv('LOCALAPPDATA');
        if isempty(base)
            base = fullfile(getenv('USERPROFILE'), 'AppData', 'Local');
        end
        dir_ = fullfile(base, 'pim', 'packages');
    else
        dir_ = fullfile(getenv('HOME'), '.pim', 'packages');
    end
end
