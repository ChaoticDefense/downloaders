# AGENTS.md

## What this repo is

Standalone one-shot downloader/updater scripts for third-party GitHub releases (Dusklight, 2Ship2Harkinian, Shipwright/SOH, Randovania). There is **no app, build, test, lint, or package tooling** — each script is self-contained, is run directly by end users, and is never imported by another file. A change to one script has no cross-file consequences.

## Script layout and behavior (do not conflate)

- `linux/dusklight-downloader.sh`, `linux/soh-downloader.sh`, `linux/2ship-downloader.sh` — install **next to the script itself** (follow symlinks, not the cwd). Non-interactive. Record the version in `<app>-version.txt`, never downgrade (compares with `sort -V`), and atomically install a single fixed-name AppImage (`dusklight.appimage` / `soh.AppImage` / `2ship.appimage`) without ever overwriting a working install mid-download. Asset selection differs per app: Dusklight matches `-linux-x86_64.AppImage` (a direct AppImage) and parses the version from the asset name; SOH matches `.appimage` (a direct AppImage); 2Ship matches `-Linux.zip`, a zip whose single inner `.appimage` is renamed to the fixed name. SOH and 2Ship take the version from the release tag (their asset names only carry a codename).
- `windows/2s2h-downloader.ps1`, `windows/soh-downloader.ps1` — "in-place" updaters: assume they are run **from inside the already-installed game folder**, extract to a temp dir, and copy the release **over the current directory**. Record the version in a `*-version.txt` file.
- `windows/dusklight-downloader.ps1`, `windows/randovania-downloader.ps1` — "versioned folder" downloaders: extract into a `<name>-<version>` folder in the cwd, then interactively offer to delete old version folders. No version file.

These two Windows behavior families are intentional and user-facing; don't unify them or "refactor" one to match the other without being asked.

## Conventions to preserve when editing or adding scripts

- All scripts hit `https://api.github.com/repos/<owner>/<repo>/releases/latest` and pick the asset by matching the asset name (PowerShell `-like` patterns like `*Win64.zip*`, or the bash `-linux-x86_64.AppImage` suffix). Version numbers are parsed out of the tag/asset name via regex.
- Windows scripts download with `curl.exe -# -L` (not `Invoke-WebRequest`) and unzip with .NET `[System.IO.Compression.ZipFile]::ExtractToDirectory` after `Add-Type -Assembly "System.IO.Compression.FileSystem"`.
- Windows scripts are interactive by design: `Read-Host` confirmations before downloading and `Pause` at the end (they are meant to be double-clicked). Preserve interactivity and the y/n prompts when editing.
- Partial downloads must never corrupt a working install: download to a temp name/folder and only move/copy into place once complete.
- Naming: `<app>-downloader.{sh,ps1}` in the platform directory.

## Verifying changes

No test harness exists. Sanity checks:

- Bash: `bash -n <script>` for syntax; the Linux script can be dry-read with `sh -x` if needed.
- PowerShell: if `pwsh` is available, parse-check with `pwsh -NoProfile -Command '[System.Management.Automation.Language.Parser]::ParseFile("<file>", [ref]$null, [ref]$err); $err'`.
- The scripts only work with network access to `api.github.com` and are interactive; running them downloads multi-hundred-MB game releases. Don't run them just to test — verify logic by reading and syntax-checking.
