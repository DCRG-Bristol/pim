function readRequirementsFile(fileName, opts)
    txt = fileread(fileName);
    lines = strsplit(txt, '\n');

    % build list of commands to run
    % and check for illegal params (note spaces)
    illegalParams = {' -i ', ' infile '};
    cmds = {};
    for ii = 1:numel(lines)
        line = char(strtrim(string(lines{ii}))); % also strips \r from CRLF files
        cmd = string(line);

        if strlength(cmd) == 0
            % ignore empty line
            continue;
        end
        if startsWith(cmd, '%')
            % ignore comments
            continue;
        end

        for jj = 1:numel(illegalParams)
            if ~isempty(strfind(line, illegalParams{jj}))
                error('Line %d of the requirements file may not contain ''%s''.', ii, strtrim(illegalParams{jj}));
            end
        end

        % if args are specified inside file, don't allow specifying w/ opts
        % if (                                                                ...
        %     opts.force                                                      ...
        %     && (...
        %         ~isempty(strfind(line, ' --force'))                         ...
        %         || ~isempty(strfind(line, ' -f'))                           ...
        %     )                                                               ...
        % )
        %     error('Cannot set ''--%s'' when ''--in-file'' is supplied.', 'force'));
        % end
        if opts.noPaths && ~isempty(strfind(line, ' --no-paths'))
            error('Cannot set ''--%s'' when ''--in-file'' is supplied.', 'no-paths');
        end
        if opts.addAllDirsToPath && ~isempty(strfind(line, ' --all-paths'))
            error('Cannot set ''--%s'' when ''--in-file'' is supplied.', 'all-paths');
        end
        if opts.localInstall && ~isempty(strfind(line, ' --local'))
            error('Cannot set ''--%s'' when ''--in-file'' is supplied.', 'local');
        end
        if (                                                                ...
            opts.localInstallUseLocal ...
            && (                                                            ...
                ~isempty(strfind(line, '--use-local'))                      ...
                || ~isempty(strfind(line, ' -e'))                           ...
            )                                                               ...
        )
            error('Cannot set ''--%s'' when ''--in-file'' is supplied.', 'use-local');
        end

        % check if installDir set on line
        if ~isempty(strfind(line, ' -d')) || ~isempty(strfind(line, ' InstallDir '))
            % warn if user also provided this line globally
            if opts.installDirOverride
                warning('The ''--install-dir'' option (''-d'') is set inside file at line %s, overriding the default install directory.', num2str(ii));
            end
        elseif ~isempty(line)
            cmd = cmd + " -d " + """" + opts.installDir + """";
        end

        % check if collection set on line
        if ~isempty(strfind(line, ' -c')) || ~isempty(strfind(line, ' Collection '))
            % warn if user also provided this line globally
            if ~strcmpi(opts.collection, 'default')
                warning('Collection (-c) ''%s'' is set inside file on line %d, overriding the default collection.', ...
                    opts.collection, ii);
            end
        elseif ~isempty(line)
            cmd = cmd + " -c " + opts.collection;
        end

        % now append opts as globals for each line in file
        if ~isempty(line)
            if opts.force
                cmd = cmd + " --force";
            end
            if opts.noPaths
                cmd = cmd + " --no-paths";
            end
            if opts.addAllDirsToPath
                cmd = cmd + " --all-paths";
            end
            if opts.localInstall
                cmd = cmd + " --local";
            end
            if opts.localInstallUseLocal
                cmd = cmd + " --use-local";
            end
            cmds = [cmds cmd];
        end
    end

    % verify
    fprintf('List of commands to be executed:\n');
    for ii = 1:numel(cmds)
        fprintf('    pim %s %s\n', opts.action, cmds{ii});
    end
    if ~opts.force && ~pimutil.confirm() % otherwise, auto-approve the below
        fprintf('Forget I asked.\n');
        return;
    end

    % run all
    for ii = 1:numel(cmds)
        % deal with "strings"
        cmd = strsplit(cmds{ii});
        jj = 1;
        while jj<length(cmd)
            if startsWith(cmd{jj},'"')
                for k = 1:length(cmd)
                    if endsWith(cmd{k},'"')
                        cmd{jj} = strjoin(cmd(jj:k),' ');
                        cmd = cmd([1:jj,k+1:end]);
                        break
                    end
                    if k == length(cmd)
                        error('I am confused')
                    end
                end
            end
            jj = jj + 1;
        end
        % run
        pim(opts.action, cmd{:});
    end
end

