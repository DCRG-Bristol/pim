function isOk = checkoutFromUrl(package)
% git checkout from url to installDir
    isOk = true;
    quote = '"';
    installDir = quote + package.installDir + quote;
    if ~(package.releaseTag == "")
        cmd = "git clone --depth 1 --branch " + package.releaseTag + " " + package.url + " " + installDir;
    else
        cmd = "git clone --depth 1 " + package.url + " " + installDir;
    end
    flag = system(char(cmd));
    if (flag ~= 0)
        isOk = false;
        warning('Clone of URL ''%s'' failed in Git. (Is ''git'' is installed on your system?)', package.url);
    end
end
