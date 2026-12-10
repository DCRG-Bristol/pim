function url = findUrl(package)
arguments
    package PimPackage
end
% find a url by searching github for the package name (or query)

url = findUrlOnGithub(package);
if url == ""
    fprintf('Could not find URL.\n');
else
    fprintf('Found url: %s\n', url);
end
end
