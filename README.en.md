# ScreenHiDPI

**Choose 2× HiDPI modes for external Mac displays from the menu bar.**
[简体中文](README.md) · macOS 13+ · Objective-C · Experimental

ScreenHiDPI lists the 2× modes that macOS exposes for each active external display.
Select a logical size and refresh rate, preview it, then confirm to remember it
when the display reconnects. Built-in displays and mirrored desktops are excluded.

**Does it work on every monitor?** No. The app has no model allowlist, but macOS,
the GPU, the cable or dock, and the display determine which modes work.
An optional tool can request additional scaled modes. macOS may ignore them.
The project does not modify color profiles, EDID, brightness, or monitor firmware.

## [Download the universal DMG](https://github.com/MichaelSongDev/ScreenHiDPI/releases/download/v0.1.1/ScreenHiDPI-0.1.1-universal.dmg)

[Release notes and checksum](https://github.com/MichaelSongDev/ScreenHiDPI/releases/tag/v0.1.1) · Apple silicon and Intel · No compiler or Python required for the menu bar app.

### Install with Homebrew

Install in one command. Homebrew automatically adds the [standalone tap](https://github.com/MichaelSongDev/homebrew-tap) and checks the release DMG against its SHA-256 digest. If you installed manually, quit and move the existing copy out of Applications first.

```sh
brew install --cask michaelsongdev/tap/screenhidpi
```

**Existing tap users** can keep using the old source. To switch, quit the app, run `brew uninstall --cask michaelsongdev/screenhidpi/screenhidpi`, then run the install command above. Omit `--zap` to retain preferences.

Open ScreenHiDPI from Applications. Both methods use the same DMG and macOS first-launch checks. To update, quit the app and run

```sh
brew update
brew upgrade --cask michaelsongdev/tap/screenhidpi
```

Before uninstalling, undo any custom override as described below, disable launch at login and quit the app.

```sh
brew uninstall --cask michaelsongdev/tap/screenhidpi
```

### Install from the DMG and get started

1. Open the DMG, drag **ScreenHiDPI** into **Applications**, then eject the disk image. Launch the installed copy.
2. Open **2×** in the menu bar and choose a display and mode. The checkmark indicates the current mode. Choosing the current mode saves it immediately.
3. After switching, select **Keep & remember** within 15 seconds or the app will try to restore the previous mode. If the screen stays blank, disconnect it and use System Settings → Displays.
4. Optionally enable **Launch at login**. macOS may require approval in Login Items.

> This build is ad-hoc signed, without Developer ID signing or Apple notarization. If macOS cannot verify the developer, check the source and checksum. Only if you trust the app, follow [Apple’s instructions](https://support.apple.com/en-us/102445) for **System Settings → Privacy & Security → Open Anyway**. Stop if macOS reports malware or damage.

Preferences are local to each display UUID and rotation. After launch, wake or display changes,
the app requests the saved geometry and refresh rate only when the exact mode is listed.
A new port or adapter may give a display a new identity. Do not run two scaling utilities
that automatically manage the same screen.

To stop, choose **Stop restoring this mode**, turn off **Launch at login**, quit and
select your preferred resolution in System Settings. Quitting leaves the current mode in place.

## Build from source (optional)

Install Apple's Command Line Tools with `xcode-select --install` if needed.
Build in a logged-in macOS desktop session.

```sh
git clone https://github.com/MichaelSongDev/ScreenHiDPI.git
cd ScreenHiDPI
make list
make run
```

## Missing the size you want?

Try the menu first. This **optional, experimental** Python 3 tool edits the model-specific
Display Override under `/Library/Displays/Contents/Resources/Overrides`.
The change affects **every unit with the same vendor and product IDs on this Mac**, across users.
It requires administrator permission for installation and recovery. No SIP changes are required.

The DMG includes this helper. For the examples below, use the display number after # in the menu and run the following command first. If using a source checkout, run `cd tools` from the project root instead.

```sh
cd /Applications/ScreenHiDPI.app/Contents/Resources
```

For a 1920 × 1080 panel,
here is an example with display **7**. Replace it with your number. Enter logical
sizes in the panel's unrotated orientation, even if the screen is mounted vertically.
Pick sizes with the panel's aspect ratio. Do not copy example numbers to an unrelated panel.

```sh
python3 override.py plan 7 1728x972 1600x900
```

Review the display, affected model, proposed sizes and recovery command. Save the
recovery command before installing. With another usable screen available, run:

```sh
python3 override.py install 7 1728x972 1600x900
```

Type the printed vendor:product pair to confirm. Run the script as your own user.
It uses sudo only for system file operations. It merges existing scale records,
backs up the original contents in `/Library/Application Support/ScreenHiDPI`,
and refuses symlinks, foreign-owned override files, and pending backups.
An existing non-root-owned file can be previewed but cannot be replaced by this tool.
Reconnect or restart, then check the 2× menu. Installing records does not select a mode.

### Undo an override

Stop restoring the mode and quit the app first. Use the exact hexadecimal pair printed
during installation, even if the monitor is disconnected. Example with a fictitious model:

```sh
python3 override.py restore aaaa:bbbb
```

Restoration checks the installed contents against the backup record, restores the original
file contents or removes the newly created override, and keeps the backup on conflict.
Reconnect or restart afterwards. Uninstalling the app alone leaves the override in place.

## How it works

For a 1728 × 972 desktop, a 2× mode reports a 3456 × 1944 backing surface.
The final signal can still be 1920 × 1080. Downsampling can soften fine detail and
increase GPU work. It does not add physical pixels or enable ProMotion.

- [Mode selection](Sources/Modes.h) checks both backing dimensions against the logical dimensions.
- [The menu bar app](Sources/main.m) uses AppKit, Core Graphics session configuration and SMAppService.
- [The optional helper](tools/override.py) encodes big-endian scale records. This format is undocumented and may change with macOS.

## Verification

`make test` runs native mode checks and Python tests with simulated file changes.
`build/ScreenHiDPI.app/Contents/MacOS/ScreenHiDPI --check-menu` constructs the menu without applying modes.
Read-only enumeration and menu creation were checked on an Apple silicon Mac with a rotated
1080p external display. Mode changes, startup registration and privileged override installation
in this general-purpose version still need testing on other hardware.

## Automated builds and releases

[GitHub Actions](https://github.com/MichaelSongDev/ScreenHiDPI/actions/workflows/release.yml) runs [the build workflow](.github/workflows/release.yml) for pushes and pull requests to `main`, manual runs and version tags. Tests and universal packaging run on macOS. Build artifacts expire after three days.

To release, update `CFBundleShortVersionString` and increment `CFBundleVersion` in `Sources/Info.plist`. Merge to `main` and push the matching `vX.Y.Z` tag on that commit. Only tag pushes can publish. The publish job uses the repository token with contents write access to create the release, attach the DMG and checksum, and sync the Homebrew Cask and download links on `main`.

The [standalone tap workflow](https://github.com/MichaelSongDev/homebrew-tap/actions/workflows/sync.yml) checks stable releases every 30 minutes and verifies the DMG, checksum file and GitHub asset digest. Scheduling may be delayed. Maintainers can also trigger a manual sync. No cross-repository write token is required.

If the release exists but synchronization failed, rerun the failed job. It checks the published files without overwriting them. Branch rules blocking direct pushes require a maintainer to merge the sync separately.

## Package the DMG

On a Mac with the Apple command line tools and Python 3 installed, run these commands from the repository root.

```sh
python3 -m venv build/package-env
build/package-env/bin/python3 -m pip install -r Packaging/requirements.txt
make dmg
```

The universal app, DMG and SHA-256 checksum are written to `build/`.
