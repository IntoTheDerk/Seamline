# <img src="Resources/Seamline.svg" width="44" alt="" align="center"> Seamline

**Make the pointer cross between stacked monitors where your eyes expect it.** Seamline is a free, open-source macOS menu bar app for curved, angled and flat displays. Calibrate from your chair and keep your current resolution, scaling and refresh rates.

[Install](#build-and-install) · [Calibrate by eye](#calibrate-by-eye) · [Supported layouts](#supported-layouts) · [Privacy](#privacy-and-removal)

![Three curved 27-inch screens above two slightly offset 32-inch screens. Seventeen orange lines on top line up with their blue partners below.](docs/curved-displays.svg)

*My three-over-two layout, illustrated with 17 guide pairs. Seamline starts with five and supports up to 25.*

## Why I built Seamline

My desk is slightly off-center. I have **three 27-inch curved monitors on top** and **two 32-inch curved monitors below**, with the bottom pair shifted a little to one side. All five run at 2560 × 1440, so they look like five equal rectangles in macOS.

From my chair, the difference was obvious. I could move straight up from a lower screen and have to hunt sideways for the pointer on the screen above. Getting the middle lined up still left the right side off.

I built Seamline so I could dial it in from my usual seat. I dragged the blue row into place, then used the slider to fine-tune the two guides on the right. Now I can look at a spot on the upper row, move straight up and find the pointer where I was looking.

## Why it works well on curved displays

On a curved screen, the edges wrap toward you. Angle the side monitors inward or sit a little off-center and the correction you need at one end can be different from the correction at the other. A single shift can get the center right and still leave the corners out.

Seamline lets you **adjust the whole row first, then fine-tune individual spots**. It fills in the positions between your guides in both directions. The same approach works for a laptop below a wide monitor, a pair of flat screens stacked vertically, or a wall of mixed-size panels. You can calibrate for your own viewing angle without measuring a single bezel.

## Build and install

You'll need macOS 14 or later, Xcode 16 or later and Swift 6. The app has no third-party package dependencies. You can build it without an Apple developer account.

```sh
git clone https://github.com/IntoTheDerk/Seamline.git
cd Seamline
swift test
./build.sh
mkdir -p "$HOME/Applications"
cp -Rn .build/Seamline.app "$HOME/Applications/"
open "$HOME/Applications/Seamline.app"
```

Open the **up/down arrow in a square** in your menu bar. A warning triangle means alignment is inactive. If the app requests Input Monitoring, you can grant it in **System Settings → Privacy & Security → Input Monitoring**, then choose **Retry** or relaunch. **Launch at Login** is optional.

<details>
<summary>Upgrading and signing locally</summary>

The copy command skips existing files. To upgrade, quit Seamline and replace the entire previous app in Finder. The build script signs the app ad hoc by default. To use an identity already in your keychain, run `SIGN_IDENTITY="Apple Development: Your Name" ./build.sh` instead. Local builds are not notarized for distribution.

</details>

## Calibrate by eye

1. **Arrange your screens.** In **System Settings → Displays → Arrange**, put the displays in the correct order in two touching rows. Open **Seamline → Calibrate Displays…** or reopen the running app in Finder.
2. **Start from your usual seat.** New layouts start centered using the widths macOS reports. Choose **Auto-align** at any time to return to that starting point and clear manual corrections in the preview.
3. **Line up the rows.** Keep **All** selected and drag the blue row until the blue lines below meet the orange lines above. Dragging right, moving the slider right and pressing the right arrow all move blue to the right.
4. **Check the outer edges.** Pick a number to isolate a pair. Use the slider for larger adjustments and the arrow keys for small nudges. **Reset** resets the selected adjustment. Each line stops before its neighbor or the screen edge.
5. **Try a crossing.** Turn off **Show guides** and move the pointer up and down wherever you work most. Choose **Save** when it feels right. **Cancel**, Escape or closing the window discards the preview.

**Need more precision?** Use **+** to add a pair in a wide gap. The new pair follows your existing alignment until you move it. Numbers follow screen order, so adding a pair can renumber the others. **−** removes the most recently added pair and its adjustment. With ten or more pairs, scroll horizontally through the numbers.

Seamline remembers the calibration for each arrangement of panel widths and logical sizes. Setups with identical dimensions share one profile. If you move your chair or change the angle of a screen, reopen calibration and adjust the affected lines. The app cannot detect your seating position.

## Supported layouts

Seamline works with **two horizontal rows of extended displays**. Each row can have a different number of monitors. Within a row the display rectangles in macOS must touch, share the same top edge and have the same logical height. The rows meet along one horizontal edge.

- Movement between rows is corrected in both directions. Left and right movement within a row stays native.
- Where the rows physically overlap, a blocked edge can still work if macOS reports outward movement. Where no matching screen exists, macOS handles the pointer as usual.
- Mirrored screens, single rows, three or more rows and staggered heights within a row are unsupported. Changing the display arrangement cancels any open preview.

## Privacy and removal

Seamline listens only for pointer movement and drags. It never requests keyboard events, captures screen contents or connects to the network. It keeps the last pointer position in memory and saves display dimensions, calibration settings and pause state locally. Profiles contain no display serial numbers. The Mac's unified log receives status changes, row counts and motion errors.

Choose **Pause Alignment** or **Quit Seamline** to restore native movement immediately. To uninstall, turn off **Launch at Login** if enabled, quit and move the app to Trash. If you granted Input Monitoring, you can revoke it in **Privacy & Security**.

## How it works

The [geometry library](Sources/SeamGeometry) converts each horizontal position to a distance from the row center, then maps it to the other row using the guide pairs. Beyond the outermost guides, the nearest correction continues to the edge.

The [menu bar app](Sources/Seamline) listens passively and moves the pointer after a crossing. During fast drags, an app may briefly see the original position. A small [Core Graphics helper](Sources/CursorMotion/CursorMotion.c) clears the local motion suppression interval during each correction and immediately reconnects hardware movement. It uses a deprecated macOS function because a cursor warp has no event source to configure. A future macOS change could bring back a brief pause.

Run `swift test` to check the geometry without moving the pointer. See the [local architecture map guide](docs/floorplan/README.md) for a code walkthrough.

[MIT license](LICENSE)
