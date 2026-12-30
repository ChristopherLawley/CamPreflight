# Privacy

The app asks for video permission only after Start Preview or Start Test. Discovery reads external video metadata in memory. A local device identifier matches the selected input across the short request. Opening the menu or diagnostics starts no video.

Preview uses a live AVFoundation layer. The sample delegate extracts timing, dimensions and drop evidence, then returns without saving buffers. There is no photo, video or audio recorder, microphone request, network entitlement, analytics, account or automatic history. Closing preview, stopping a run, closing or minimizing diagnostics, interruption, disconnect, reported failure, timeout and quit end capture. macOS controls the timing of permission prompts, device startup and teardown.

The most recent diagnostic result stays in memory until another diagnostic run or quit. Save Summary opens a system save panel. The UTF-8 text contains the request, metrics, outcome and fixed guidance. It excludes names, device IDs, raw errors, wall-clock dates, paths and imagery. Choosing a synced destination may sync the file through that service. macOS can independently retain normal system records such as permissions, recent file choices and diagnostics.

The app cannot prevent other software from taking screenshots or capturing your screen. Keep a live preview off shared displays. To review access, use System Settings → Privacy & Security → Camera.

The USB power detail uses the video device’s reported transport type. CamPreflight does not open USB services, query a battery or measure current. The bundled tests use synthetic devices and in-memory samples. They require no personal photos, recorded video or microphone access.
