Package Installer for Matlab (pim)
==================================

A simple package manager for Matlab (inspired by `pip <https://github.com/pypa/pip>`_. Downloads packages from GitHub repositories (by name or url), local folders, or any other url pointing to a .zip file. Matlab Central's File Exchange is not supported: most entries link to a GitHub repository, so install from that.

This has been slightly edited to suite the style used in the dcrg repositories.

Quickstart
----------
| Downlaod the latest Binary from the github repository https://github.com/DCRG-Bristol/pim/releases
| run the binary **pim.mltbx** with Matlab open

writing ``pim freeze`` should now complain no packages are installed.

The following is a brief list of pim commands:

- `pim install [package-name]`: install package by name
- `pim uninstall [package-name]`: remove package, if installed
- `pim search [package-name]`: search GitHub for a package given its name
- `pim update [package-name]`: reinstall a package (or all packages) to get the latest version
- `pim freeze`: lists all packages currently installed, as a requirements file
- `pim init`: adds all installed packages to path (run when Matlab starts up)
- `pim clear`: uninstall all pacakges
- `pim install -i [myfile.txt]`: install a set of packages from a file

Install a single package
************************

Install (searches Github)::

    pim install export_fig

When installing, pim checks for a file in the package called `install.m`, which it will run after confirming (or add `--force` to auto-confirm). It also checks for a file called `pathlist.txt` which tells it which paths (if any) to add.

**Install a Github release (by tag, branch, or commit)** ::

    pim install matlab2tikz -t 1.0.0
    pim install matlab2tikz -t develop
    pim install matlab2tikz -t ca56d9f

**Uninstall** ::

    pim uninstall matlab2tikz

When uninstalling, pim checks for a file in the package called `uninstall.m`, which it will run after confirming (or add `--force` to auto-confirm).

**Search without installing** ::

    pim search export_fig

**Install from a url** ::

    pim install export_fig -u https://github.com/altmany/export_fig.git
    pim install my_package -u https://example.com/my_package.zip

.. note:: 
    When specifying Github repo urls you must add the '.git' to the url.

**Install local package** ::

    pim install my_package -u path/to/package

The above uses `path/to/package` where it is: nothing is copied, so edits take effect straight away, its `pathlist.txt` is read again each time pim runs, and `pim uninstall` never deletes your folder. Add `--copy` to copy it into the default install directory instead (it is then fixed at install time, and `pim update my_package` copies it again). pim treats `-u` as a folder when it is an existing folder on your computer. A folder whose name ends in `.git` is cloned as a git repository instead (add `--copy` to copy it as a plain folder). The old `--local`, `--use-local` and `-e` options are no longer needed: pim warns and ignores them.

The name can be left out when you give a folder or url: ``pim install -u path/to/package`` uses the name in the package's `version.txt` (see below), or else the folder's name. The same works for urls: the name comes from the downloaded package's `version.txt`, or else the repository or file name (``pim install -u https://github.com/owner/baff.git`` installs `baff`).

**Overwrite existing packages** ::

     pim install matlab2tikz --force

Without `--force`, pim leaves an installed package alone and tells you if it was installed at a different tag than the one you asked for. If a replacement fails, the previous copy is put back.

**Update packages** ::

     pim update matlab2tikz
     pim update

This downloads the package again from where it came from (for packages installed by name, it looks for the newest release), keeping the same tag. With no name, every installed package is updated. Packages used in place (a folder given with `-u`) run from your own folder, so there is nothing to update.

**See what a command would do** ::

     pim install matlab2tikz --dry-run
     pim update --dry-run
     pim uninstall matlab2tikz --dry-run
     pim clear --dry-run

`--dry-run` lists what would be downloaded, removed or added to the path, and changes nothing. `uninstall` and `clear` always list what they will remove (and whether the folder is deleted or kept) before asking you to confirm.

**Install/uninstall packages in a specific directory** ::
     
     pim install matlab2tikz -d /Users/mobeets/mypath
     
The default installation directory is a hidden per-user folder: `%LOCALAPPDATA%\pim\packages` on Windows, `~/.pim/packages` on macOS and Linux.

**Installing multiple packages from file** ::

    pim install -i /Users/mobeets/example/requirements.txt

Specifying a requirements file lets you install multiple packages at once. See 'requirements-example.txt' for an example. Make sure to provide an absolute path to the file!

To automatically confirm the list of installations without being prompted, set `--approve`. Packages that are already installed are skipped. Note that this is only available when installing packages from file.

**Saving what you have installed** ::

    pim freeze
    pim freeze -o requirements.txt

`pim freeze` prints your installed packages as a requirements file (one `name -u url -t tag` line each, folders used in place are written as `name -u folder`, copied ones with `--copy`), and `-o` writes it to a file. Give that file to someone else, or to a new computer, and `pim install -i requirements.txt` installs the same packages. Packages installed by name are written with the url of the release that was found, so they are reinstalled at the same version.

Package names and version.txt
------------------------------

pim identifies a package by its name (what you type to uninstall it). A package can say what it is called in its `version.txt`, which has the version on line 1 and, optionally, the name on line 2::

    0.1.0.8
    baff

Keeping the version on line 1 means code that reads only the first line (e.g. a `get_version` function) keeps working. The name is one word (letters, digits, `_`, `-` or `.`, starting with a letter). The version must be dotted numbers only, such as `1.2.0` or `0.1.0.8` (not `v1.2` or `1.2-beta`). If line 1 isn't like that, pim treats the package as having no version and no name, so `>=` checks in dependencies can't be made. A file that doesn't look like this is ignored, and pim never guesses.

- When you leave the name out, a local folder is installed under the name in its `version.txt`, or failing that the folder's own name. pim tells you which it used.
- If you do type a name that differs from the one in `version.txt`, your name is used and pim warns you. pim also warns if two installed packages go by the same name.
- Names ignore case (`Baff` and `baff` are the same package), like Windows folders.
- For a package used in place (a folder given with `-u`), the name is read from `version.txt` each time pim runs.
- For a url, pim downloads the package first and then takes the name from its `version.txt`. If there is no name there it uses the repository or file name from the url (and says so). So `pim install -u https://github.com/owner/some-repo.git` installs under whatever name the package gives itself, even if the repository is called something else. Downloads go into a temporary `.pim-staging-*` folder first, so an existing copy is only replaced once the new one has arrived.

Dependencies
------------------------------

A package can list the packages it needs in a file called `requirements.txt` at its top level. The format is the same as `pim install -i`, with an optional minimum version after the name:

::

    baff
    utils>=0.2.0
    owner/maths>=1.0 -u https://github.com/owner/maths.git -t v1.0.2

- **Installing**: after a package is installed, pim reads its `requirements.txt`. Anything not installed yet is installed too (and its own `requirements.txt` after that, so nested dependencies work). A needed package with no `-u` is looked up on GitHub by name, so give a url for anything that isn't easy to find. `owner/name` is shorthand for `https://github.com/owner/name.git`.
- **Already installed**: a package that is already there is never replaced, whatever its source. It counts if its pim name *or* the name on line 2 of its `version.txt` matches, ignoring case and any `owner/` prefix. A package you use in place (`-e`) satisfies any tag. `--force` is not passed on to dependencies, so their `install.m` still asks first.
- **Versions**: `name>=0.2.0` is checked against line 1 of the installed package's `version.txt` (numbers compared part by part, so `1.10` is newer than `1.9`, and missing parts count as 0). If the installed copy is too old, or has no version, pim warns and suggests `pim update name`. It does not choose or change versions for you: there is no solver, and if two packages want different tags of the same package, the first one installed stays and pim warns about the other.
- **Init and uninstall**: `pim init` warns about needed packages that are missing or too old. `pim uninstall` still removes what you ask for, but first says which other installed packages need it.
- **Not allowed in a shipped file**: a url that is a folder on your computer, `--copy`, `-d`, `-c`, `--force` and similar options that change where or how pim installs. A line pim can't read (e.g. a Python `requirements.txt`) is skipped, with one warning.

pim remembers each package's version (shown by `pim update`, `pim uninstall` and when you try to install something that is already installed). Older versions of pim ignore `requirements.txt`, so a package that depends on others still installs with them, just without the dependencies being fetched.

What it does
---------------

By default, pim installs all Matlab packages to the hidden per-user folder (`%LOCALAPPDATA%\pim\packages` on Windows, `~/.pim/packages` on macOS and Linux), outside the toolbox so upgrading pim never deletes your packages. Use `-d <dir>` to install somewhere else, or set the `PIM_INSTALL_DIR` environment variable to change the default.

If you restart Matlab, you'll want to run `pim init` to re-add all the folders in the installation directory to your Matlab path. Better yet, just run `pim init` from your Matlab `startup script <http://www.mathworks.com/help/matlab/ref/startup.html>`_.

Which directoies are added to the path
-----------------------------------------

pim picks the folders to add to the path in this order:

1. the folder given with `-n <folder>` when installing
2. the folders listed in the package's `pathlist.txt` (one per line, relative to the package folder)
3. the package folder itself, if it contains `.m` files
4. otherwise the first of `bin`, `src`, `lib`, `code` or `tbx` that contains `.m` files

Use `--all-paths` to add every sub-folder instead, or `--no-paths` to add nothing.

For a package used in place (a folder given with `-u`), this is worked out again every time pim runs (so `pim init` picks up edits to your `pathlist.txt`). For a package pim copied or downloaded, it is decided at install time: run `pim update <name>` after changing the source.

`pim init` also takes folders off the path that are inside an installed package's folder but are no longer wanted (for example, a folder you removed from `pathlist.txt`). Folders outside your packages, such as ones you added yourself, are never touched. `pim init --dry-run` lists what it would remove.

pim keeps track of the packages it's downloaded in matlab preferences.

Requirements
---------------
pim needs Matlab R2021a or later (tested on R2025a to R2026b, including with `-nojvm`) and works on Windows, macOS and Linux. Installing from non-GitHub `.git` urls needs `git` on your path.
