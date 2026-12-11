function v = pimVersion()
% The version of pim that is running, as a string ("" if it can't be found).
%
% An installed toolbox has its version in resources/mpackage.json (written when
% the toolbox is packaged); a checkout of the repository has version.txt next
% to the tbx folder.
    tbx = fileparts(fileparts(mfilename('fullpath')));
    v = "";
    manifest = fullfile(tbx, 'resources', 'mpackage.json');
    if isfile(manifest)
        try
            info = jsondecode(fileread(manifest));
            if isfield(info, 'version')
                v = string(info.version);
                return;
            end
        catch
        end
    end
    v = pimutil.readVersionFile(fileparts(tbx)).version;
end
