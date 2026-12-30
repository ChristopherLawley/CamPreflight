# Operator checklist

Use the exact verified bundle, on a Mac and camera you control. The synthetic suite needs neither camera access nor a GUI. Run each manual check separately and record pass, fail or untested for the exact build. Keep results and machine details outside the source tree.

1. Record revision, executable SHA-256 and macOS version. Launch the bundle. Locate the menu-bar webcam. Open and dismiss it, open diagnostics and refresh. Expect no video request or live indicator.
2. Navigate with keyboard and VoiceOver. Confirm headings, camera names, selected mode, power explanation, Start, Stop, results and Save are understandable without color. Resize the window and check large text, light/dark mode, scrolling and focus recovery.
3. With a camera pointed at a nonpersonal subject, explicitly choose Start Preview. Check that denial or closing during permission leaves no live stream. After an approved start check framing, ON indicator, Escape, click-away, direct transition to diagnostics, timeout and Quit. The indicator must clear after teardown. Check macOS privacy indicators independently.
4. Start a test. Check the warmup, ten measured seconds, observed dimensions, frame timing and automatic stop. Cancel, minimize, close and quit during separate runs. Confirm no automatic restart, stale result, microphone prompt or media file. Try another app using the camera and verify actionable failure.
5. Unplug halfway through. Confirm partial results and a disconnect or interruption, then reconnect, refresh and explicitly reselect. Compare Full HD and 4K only when offered. Check the camera’s own USB power state independently.
6. Cancel a save, then save locally. Inspect the text for only aggregate values. Check for unexpected file writes and network activity with an approved local inspection method. Record observations without personal media. Retain no raw device logs.

## Camera release on the EOS R50 V

Use an already authorized second app with a local video preview. Point the camera at a nonpersonal subject. Keep recording, streaming to others and calls off. [Canon’s USB streaming guide](https://cam.start.canon/en/C021/manual/html/UG-07_Network_0260.html) describes the camera’s **LIVE** display while an app shows video.

1. Quit all camera clients. Confirm **LIVE** is off. As a baseline, preview the R50 V in the second app alone. Confirm fresh motion and **LIVE**, then quit it and wait for **LIVE** to clear.
2. In CamPreflight, select the same R50 V and start preview. Confirm moving video and **LIVE**. Dismiss the popover. Leave CamPreflight running and wait for its **ON** indicator and the camera’s **LIVE** indicator to clear.
3. Without unplugging, restarting or quitting CamPreflight, open the second app again. Select the same input. Confirm fresh moving video and **LIVE**. Close that client and confirm **LIVE** clears again.
4. Repeat the handoff after **Stop Test** and after a complete diagnostic timeout. Start each run with the second client closed. Record each exit path separately.

Pass only when the second client gets fresh frames without intervention. If **LIVE** stays on, another client is active, the baseline fails or the preview is frozen, record the symptom and leave that path unverified. The indicator alone cannot prove release, frame rate or power delivery.
