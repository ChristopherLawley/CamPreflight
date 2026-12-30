<img src="Docs/AppIcon.png" width="128" height="128" alt="CamPreflight app icon">

# CamPreflight

Check an external camera from the macOS menu bar before a call or a shoot. Preview the framing, then compare the mode you requested with the size and frame rate your Mac actually received.

**Source only** · macOS 14 or later · Swift 6 · [MIT](LICENSE)

CamPreflight does not record video or audio. It has no account, analytics, network service or third-party package dependencies.

## Build and open

Use a Mac with Xcode 26 or later selected and the macOS 26 SDK or newer. Clone into a local folder outside iCloud Drive or other file providers. No signing account is needed.

```sh
git clone https://github.com/ChristopherLawley/CamPreflight.git
cd CamPreflight
./script/build_and_run.sh --build-only
open "dist/CamPreflight.app"
```

The script builds a sandboxed app for your Mac and applies a local ad hoc signature. It does not install a login item. Look for the webcam icon in the menu bar. There’s no Dock icon.

To build and open in one step, quit any running copy and use `./script/build_and_run.sh`. If Finder metadata prevents signing, build outside a synced folder or set `PREFLIGHT_DIST` to an absolute local, unsynced directory. Open the app at the path printed by the script. A rebuild can change how macOS recognizes the app for camera access.

## In one minute

1. Click the webcam icon and pick a camera. Opening the menu does not start video.
2. Choose **Start Preview** (⌘Return). Allow camera access if you want to continue. If the macOS prompt dismisses the popover, reopen it and start again. The preview ends on dismissal, Stop, or after a 12-second streaming window. The menu-bar icon changes to **ON** during a request or run, including startup and teardown.
3. Choose **Open Diagnostics…** (⌘D). Preview ends. Check the advertised formats, choose a request and press **Start Test** (⌘Return). The first two seconds are warmup. Measurement runs for the next ten seconds.
4. Compare the request with **Last delivered** and **Average fps**. Review the timing and drop counts. **Save Summary…** (⌘S) is optional. Choose a local folder to keep the text on your Mac.
5. Escape stops a run. Closing or minimizing diagnostics cancels it. The menu-bar app stays available until **Quit**. Reconnect a missing camera, refresh (⌘R), select it and start a fresh check.

External AVFoundation video inputs may include virtual devices. The app doesn't certify USB compliance. Inputs exposing audio or muxed media on the same device are excluded. A separate UAC microphone is ignored. A camera busy in another app may need that app closed first.

## Canon EOS R50 V

Use Canon’s [USB (UVC/UAC) streaming instructions](https://cam.start.canon/en/C021/manual/html/UG-07_Network_0260.html). Switch to movie recording, select USB (UVC/UAC) streaming, confirm and connect a data-capable cable when prompted. Use native USB streaming. No webcam utility is required for this mode.

**The EOS R50 V does not record video to its SD card during USB streaming.** To record in-camera, exit USB streaming, return to normal movie shooting and play back a short test clip from the card before filming.

- For a powered setup, try Full HD around 30 fps if offered. After connecting, while the camera is **not LIVE**, use Q → Power over USB → On. Canon specifies a USB Power Delivery source providing at least 5 V / 1.5 A and a compatible cable. Begin with a charged battery. Its level can still fall.
- For a battery-powered comparison, try 4K around 30 fps with Power over USB off **only if the camera and Mac offer it**. Canon restricts certain higher streaming sizes when USB power or Smooth skin movie is on. Use Q → Streaming size while streaming is stopped. Follow the camera’s prompts to disconnect and repeat USB streaming setup, then refresh the Mac list.
- Those are comparison targets, not test results. 29.97 and 30 are distinct requests. Check the camera display for power information. [Why power can read Unknown](Docs/Power.md).

CamPreflight measures the incoming USB stream. Its dimensions and frame rate can differ from the camera’s internal movie recording settings. To check that another app can use the camera after a run, follow the [camera release test](Docs/Validation.md#camera-release-on-the-eos-r50-v).

## Reading the results

The request picker lists endpoints and common rates within each advertised range. Identical size/rate pairs across pixel formats are combined. The app asks AVFoundation for the first matching native format and frame duration. Another client, the driver or the camera may change what arrives. A matching size alone says nothing about focus, original sensor readout, duplicate content or sustained performance.

- **Last delivered** reads the pixel buffer dimensions or the encoded sample’s video description. Size changes are counted. Invalid samples are excluded from timing. A frame with usable dimensions and invalid time still counts toward delivery.
- **Average fps** counts frames per measured wall-clock second, including silent periods. **Minimum fps** is the inverse of the longest valid presentation interval, not a rolling one-second minimum. A stall at the end can lower average without changing minimum. The timer starts after session startup. Permission, startup and teardown can add time.
- **Jitter** is the population standard deviation of valid presentation intervals. A gap exceeds 1.5 requested intervals. [AVFoundation drop callbacks](https://developer.apple.com/library/archive/technotes/tn2445/_index.html) may describe an unknown number of missing frames. A discontinuity flag, non-increasing timestamp or interval longer than the test resets timing. Counts can overlap. Never add them into an estimated lost-frame count.
- **Full sample** requires the complete window, at least 20 valid intervals, no invalid samples and no discontinuities. A full sample can still reveal an issue. A steady result also requires matching size, no size changes, gaps or drops, average rate within 3% or 0.2 fps (whichever is larger), mean interval within 3% and jitter within 10% of target interval. These are screening thresholds. A short check cannot certify a long take.
- An observed disconnect ends the test with a partial result. Some drivers signal an error or interruption first. Reconnection never initiates a stream. Every start is a new run. A separate preview leaves the last diagnostic report intact.

## Tests and verification

For a fast check from the project root, run the privacy checks and synthetic tests. Neither command opens a camera.

```sh
./script/check-privacy.sh
swift test
```

For CI or a full local check, use a fresh Git checkout before building. The verification command checks the revision and working tree, runs the privacy checks and tests, builds the app in temporary storage, and checks its signature, Info.plist and entitlements. It does not launch the app. Successful verification removes the temporary build.

```sh
./script/verify.sh "$(git rev-parse HEAD)"
```

The Swift Testing summary lists the test results. A separate XCTest summary may show zero. See the [operator checklist](Docs/Validation.md) for optional hardware and accessibility checks.

## Distribution and license

This repository provides source code under the [MIT License](LICENSE). It does not include a prebuilt installer or a Developer ID signed, notarized download. Build locally. Gatekeeper may block a copy transferred from another Mac.

[Changelog](CHANGELOG.md) · [Privacy](PRIVACY.md) · [Contributing](CONTRIBUTING.md)
