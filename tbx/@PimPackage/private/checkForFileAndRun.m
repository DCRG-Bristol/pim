function checkForFileAndRun(installDir, fileName, opts)
fpath = fullfile(installDir, fileName);

% check for install file and read comments at top
fid = fopen(fpath);
if fid == -1
    return;
end
lines = {};
line = '%';
while ~isnumeric(line) && numel(line) > 0 && strcmpi(line(1), '%')
    line = fgetl(fid);
    if ~isnumeric(line) && numel(line) > 0 && strcmpi(line(1), '%')
        lines = [lines line];
    end
end
if fid ~= -1
    fclose(fid);
end

% verify
fprintf('Found ''%s'' in ''%s''.\n', fileName, fpath);
if numel(lines) > 0
    fprintf('Showing help information:\n');
    disp(strjoin(lines, '\n'));
end
if ~opts.force
    if ~pimutil.confirm(['Run ' fileName ' (Y/N)? '])
        fprintf('Skipping ''%s''.\n', fileName);
        return;
    end
    fprintf('Running ''%s'' ...\n', fileName);
else
    fprintf('Running ''%s'' in ''--force'' mode.\n', fileName);
end

% run
run(fpath);
end

