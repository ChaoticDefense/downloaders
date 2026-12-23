#!/usr/bin/env bash

# 2Ship2Harkinian downloader (Linux)
#
# Downloads the latest 2Ship2Harkinian release for Linux from GitHub. The
# Linux build is a zip containing the AppImage (e.g.
# 2Ship-Battler-Bravo-Linux.zip); the -Linux.zip suffix is also what
# excludes the Win64 and Mac zips. The AppImage inside the zip is renamed to
# a fixed name, so the install keeps one stable name no matter what the
# release ships.
#
# Everything sits next to this script, with no folders:
#
#     2ship-downloader.sh
#     2ship.appimage          the AppImage itself
#     2ship-version.txt       the version currently installed
#
# The version file is what says what is installed, so the AppImage can keep a
# fixed name and be overwritten in place on upgrade instead of piling up.
#
# Files are placed next to this script, so it can be run from anywhere.
# It takes no arguments.
#
# Requires bash, curl and python3.

set -euo pipefail

# Asset suffix to look for
suffix="-Linux.zip"

# What the AppImage is called, and the file recording its version
appimage_name="2ship.appimage"
version_file="2ship-version.txt"
zip_name="2ship-linux.zip"
extract_dir=".2ship-extract"

# Work out the directory holding this script, following any symlinks, so the
# install lands beside the downloader rather than in the caller's cwd.
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do
    link_dir="$(cd -P "$(dirname "$src")" && pwd)"
    src="$(readlink "$src")"
    case "$src" in
        /*) ;;
        *) src="$link_dir/$src" ;;
    esac
done
script_dir="$(cd -P "$(dirname "$src")" && pwd)"

# Install next to this script
cd -- "$script_dir"

# The download, extraction and rename create temporary files; make sure they
# are removed no matter how the script leaves, so a failed run never leaves
# litter or a half-installed AppImage behind.
cleanup() {
    rm -rf -- "$extract_dir"
    rm -f -- "$zip_name.part" "$zip_name"
}
trap cleanup EXIT

# Define the URL for the latest release
url="https://api.github.com/repos/2ship2harkinian/2ship2harkinian/releases/latest"

# Find the release tag and the browser_download_url of the -Linux.zip asset
asset="$(
    curl -fsSL "$url" | python3 -c '
import json, sys

suffix = sys.argv[1]
release = json.load(sys.stdin)
for a in release.get("assets", []):
    if a["name"].endswith(suffix):
        print(release["tag_name"], a["browser_download_url"])
        break
else:
    sys.stderr.write("error: no asset ending in %s in the latest release\n" % suffix)
    sys.exit(1)
' "$suffix"
)"

read -r latest_version download_url <<<"$asset"

# Read the installed version, if it was recorded. Anything unrecognised is
# treated as no record at all, so a damaged file just triggers a fresh install.
installed_version=""
if [ -f "$version_file" ]; then
    installed_version="$(tr -d '[:space:]' <"$version_file")"
    case "$installed_version" in
        "" | .* | *. | *[!0-9.]*) installed_version="" ;;
    esac
fi

# Work out whether to download. sort -V is used for the comparison so that
# 5.0.10 correctly beats 5.0.9.
if [ -z "$installed_version" ]; then

    echo "No 2Ship2Harkinian found. Installing $latest_version..."

elif [ ! -f "$appimage_name" ]; then

    # The version file survived but the AppImage did not, so reinstall.
    echo "Installed 2Ship2Harkinian $installed_version is missing $appimage_name. Reinstalling $latest_version..."

elif [ "$latest_version" = "$installed_version" ]; then

    echo "2Ship2Harkinian $installed_version is already up to date."
    exit 0

elif [ "$(printf '%s\n%s\n' "$latest_version" "$installed_version" | sort -V | head -1)" = "$installed_version" ]; then

    echo "Updating 2Ship2Harkinian $installed_version -> $latest_version"

else

    # Only reachable if the latest release is older than what is installed,
    # e.g. a release was withdrawn. Never downgrade over a newer build.
    echo "Installed 2Ship2Harkinian $installed_version is newer than the latest release ($latest_version). Leaving it alone."
    exit 0

fi

# Download to a temporary name and only extract it once complete, so an
# interrupted download can never destroy a working install.
if ! curl -# -fL -o "$zip_name.part" "$download_url"; then
    echo "error: download failed" >&2
    exit 1
fi
mv -f -- "$zip_name.part" "$zip_name"

# Extract to a temporary directory so the real AppImage is only replaced
# once we have a complete, verified one to hand.
rm -rf -- "$extract_dir"
mkdir -- "$extract_dir"
python3 -c '
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])
' "$zip_name" "$extract_dir"

# The AppImage inside the zip is renamed to the fixed name; there must be
# exactly one so we never guess which file is the game.
mapfile -t found < <(find "$extract_dir" -type f -iname '*.appimage')
if [ "${#found[@]}" -ne 1 ]; then
    echo "error: expected exactly one .appimage in the release zip, found ${#found[@]}" >&2
    exit 1
fi
mv -f -- "${found[0]}" "$appimage_name"

# An AppImage is only runnable once the executable bit is set
chmod +x "$appimage_name"

# Record the version last, so a failed download leaves the previous version
# recorded and the next run retries rather than thinking it is up to date.
printf '%s\n' "$latest_version" >"$version_file.part"
mv -f -- "$version_file.part" "$version_file"

echo "2Ship2Harkinian $latest_version installed to $appimage_name"
