# ScreenHiDPI

**Choose 2× HiDPI modes for external Mac displays from the menu bar.**
[简体中文使用指南](README.zh-CN.md) · macOS 13+ · Objective-C · Experimental

ScreenHiDPI lists the 2× modes that macOS exposes for each active external display.
Select a logical size and refresh rate, preview it, then confirm to remember it
when the display reconnects. Built-in displays and mirrored desktops are excluded.

**Does it work on every monitor?** No. The app has no model allowlist, but macOS,
the GPU, the cable or dock, and the display determine which modes work.
An optional tool can request additional scaled modes. macOS may ignore them.
The project does not modify color profiles, EDID, brightness, or monitor firmware.

## Try it

Install Apple's Command Line Tools with `xcode-select --install` if needed.
Build in a logged-in macOS desktop session.

```sh
git clone https://github.com/MichaelSongDev/ScreenHiDPI.git
cd ScreenHiDPI
make list
make run
```

1. `make list` builds the app and prints the current mode and all eligible 2× modes. It makes no display changes.
2. In the **2×** menu, choose your external display and a mode. The checkmark shows the current mode. Selecting the current mode remembers it immediately.
3. For a change, choose **Keep & remember** within 15 seconds. Otherwise the app attempts to restore the previous mode. Start with a refresh rate you know works. If a display remains blank, disconnect it and use System Settings → Displays.
4. For login startup, quit the app, move `build/ScreenHiDPI.app` to Applications, reopen it there and enable **Launch at login**. macOS may require approval in Login Items. Builds are locally ad-hoc signed. Rebuilding or moving the app may require registering it again.

Preferences are local to each display UUID and rotation. After launch, wake or display changes,
the app requests the saved geometry and refresh rate only when the exact mode is listed.
A new port or adapter may give a display a new identity. Do not run two scaling utilities
that automatically manage the same screen.

To stop, choose **Stop restoring this mode**, turn off **Launch at login**, quit and
select your preferred resolution in System Settings. Quitting leaves the current mode in place.

## Missing the size you want?

Try the menu first. This **optional, experimental** Python 3 tool edits the model-specific
Display Override under `/Library/Displays/Contents/Resources/Overrides`.
The change affects **every unit with the same vendor and product IDs on this Mac**, across users.
It requires administrator permission for installation and recovery. No SIP changes are required.

Use `make list` to find the current display number. For a 1920 × 1080 panel,
here is an example with display **7**. Replace it with your number. Enter logical
sizes in the panel's unrotated orientation, even if the screen is mounted vertically.
Pick sizes with the panel's aspect ratio. Do not copy example numbers to an unrelated panel.

```sh
python3 tools/override.py plan 7 1728x972 1600x900
```

Review the display, affected model, proposed sizes and recovery command. Save the
recovery command before installing. With another usable screen available, run:

```sh
python3 tools/override.py install 7 1728x972 1600x900
```

Type the printed vendor:product pair to confirm. Run the script as your own user.
It uses sudo only for system file operations. It merges existing scale records,
backs up the original contents in `/Library/Application Support/ScreenHiDPI`,
and refuses symlinks, foreign-owned override files, and pending backups.
An existing non-root-owned file can be previewed but cannot be replaced by this tool.
Reconnect or restart, then run `make list`. Installing records does not select a mode.

### Undo an override

Stop restoring the mode and quit the app first. Use the exact hexadecimal pair printed
during installation, even if the monitor is disconnected. Example with a fictitious model:

```sh
python3 tools/override.py restore aaaa:bbbb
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
