<p align="center"><img src="Resources/Seamline.svg" width="116" alt=""></p>

# Seamline

Seamline is a free macOS menu bar app that keeps the pointer lined up when it moves between two rows of different-sized monitors. It leaves your resolution, refresh rate, scaling and display arrangement alone.

Three 27-inch monitors above two 32-inch monitors are a good example. If every display is 2560 × 1440, macOS draws five equal rectangles. A point halfway across the upper-left screen can land several centimeters away from where you expect on the lower-left screen. Seamline uses the reported panel widths to match the physical position across the join.

## Build and install

Use macOS 14 or later with Xcode 16 or later and Swift 6. No package downloads or developer account are required.

```sh
git clone https://github.com/IntoTheDerk/Seamline.git
cd Seamline
swift test
./build.sh
mkdir -p "$HOME/Applications"
cp -Rn .build/Seamline.app "$HOME/Applications/"
open "$HOME/Applications/Seamline.app"
```

The copy command skips existing files. For an upgrade, quit Seamline and replace the entire previous app in Finder. The build script uses an ad hoc signature by default. To sign locally using an identity already in your keychain, run `SIGN_IDENTITY="Apple Development: Your Name" ./build.sh` instead. These builds are for local use and are not notarized for distribution.

## Set up the two rows

1. In **System Settings → Displays → Arrange**, place each display in the correct row and order. Touch the two rows along one horizontal edge. Within each row, keep the screens touching, aligned and the same logical height.
2. Open the **up/down arrow in a square** in the menu bar. Check the number of displays and their widths in millimeters. A warning triangle means the listener is inactive. If the app requests Input Monitoring, allow it only if you want to use this feature, then choose **Retry** or relaunch.
3. Start with the row centers aligned. If the lower row is physically 30 mm to the right of center, choose **Adjust Lower Row…** and enter `30`. Use `-30` for left or `0` to reset. The adjustment applies across setups.
4. Move vertically across the center, then near the left and right ends. Try dragging a window as well. Toggle **Pause Alignment** to compare with native behavior. **Launch at Login** is optional.

## How it works

Seamline reads each screen's Core Graphics bounds and reported physical width. For each crossing, it converts the horizontal position to millimeters from the row center and finds the matching location in the other row. Horizontal moves within a row stay native. When macOS stops the pointer at a logical edge, outward movement can still cross if there is physical overlap and the system delivers a movement delta.

The app listens passively. It moves the pointer after a crossing and leaves the original event intact. A small [Core Graphics helper](Sources/CursorMotion/CursorMotion.c) temporarily clears the local motion suppression interval during each correction and reconnects hardware movement immediately. This uses a deprecated macOS function because a cursor warp has no event source to configure. If a future macOS version ignores it, vertical crossings may briefly pause. During fast drags, an app may briefly see the original location. Panels that report inaccurate dimensions, curved or angled arrangements, bezels and gaps can affect precision. Where there is no physical match, macOS keeps its normal behavior. Mirroring, a single row, more than two rows and uneven layouts within a row are unsupported. The menu updates after display changes and wake.

## Privacy and removal

The listener subscribes only to mouse movement and drag events. It does not request keyboard events, capture screen contents, store pointer history or connect to the network. The last pointer position stays in memory. The app saves pause and offset preferences locally and logs startup or status changes including row counts to the Mac's unified log.

Choose **Pause Alignment** or **Quit Seamline** for immediate native behavior. To uninstall, turn off **Launch at Login** if enabled, quit and move the app to Trash. If you granted Input Monitoring, you can revoke it in **Privacy & Security**.

## Development

The [geometry library](Sources/SeamGeometry) handles layout and crossings. The [menu bar app](Sources/Seamline) owns the event listener and controls. Run `swift test` to check the geometry without moving the cursor. See the [local architecture map guide](docs/floorplan/README.md) for a walkthrough.

[MIT license](LICENSE)
