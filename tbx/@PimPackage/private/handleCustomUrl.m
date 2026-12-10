function url = handleCustomUrl(url, releaseTag)
% Prepare a url for downloading as a zip.
%   - GitHub repo urls ending in .git become <repo>/zipball/<tag|branch|hash>
%     (default branch if no release tag is given)
%   - anything else is assumed to point straight at a zip file and is left alone

arguments
    url string
    releaseTag string = ""
end

if endsWith(url, ".git")
    if ~contains(url, "github.com")
        error('Only GitHub .git urls can be downloaded as a zip; use git clone for others.')
    end
    url = extractBefore(url, strlength(url) - 3);
    if releaseTag == ""
        ref = "HEAD";
    else
        ref = releaseTag;
    end
    url = url + "/zipball/" + ref;
end

end
