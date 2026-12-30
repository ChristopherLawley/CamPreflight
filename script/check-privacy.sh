#!/bin/bash
# Source tripwires. These do not prove runtime behavior.
set -euo pipefail
cd "$(dirname "$0")/.."
deny() {
  if grep -Enr --include='*.swift' "$1" Sources; then
    echo "Review required: $2" >&2
    exit 1
  fi
  echo "OK  $2"
}
deny 'AVCapture(MovieFile|File|Photo|Audio)|AVAssetWriter|AVAudio|AVCaptureStillImage|CGImageDestination|AVAssetExport|VideoToolbox' 'no recorder or audio APIs'
deny 'URLSession|NSURLConnection|NWConnection|import (Network|WebKit)|Analytics|Telemetry|OSLog|Logger\(|print\(' 'no network, telemetry or sample logging'
deny 'UserDefaults|FileManager|\.write\(to:|FileHandle|NSPasteboard|NSKeyedArchiver' 'no direct persistence or clipboard'
deny 'IOServiceMatching|IORegistryEntry|IOUSBHostDevice|Process\(' 'no USB probing or shell helpers'
test "$(grep -rh 'requestAccess(for:' Sources | wc -l | tr -d ' ')" = 1
grep -q 'requestAccess(for: .video)' Sources/CameraKit/ExternalCameras.swift
test "$(grep -rh 'startRunning()' Sources | wc -l | tr -d ' ')" = 1
grep -q 'session.stopRunning()' Sources/CameraKit/VideoStream.swift
grep -q 'output.setSampleBufferDelegate(nil, queue: nil)' Sources/CameraKit/VideoStream.swift
echo 'OK  one permission path, one start path and explicit teardown'
test "$(grep -rh '\.fileExporter(' Sources | wc -l | tr -d ' ')" = 1
if grep -E 'uniqueID|testedName|localizedName|Date\(' Sources/PreflightCore/Report.swift; then exit 1; fi
echo 'OK  single summary export and no identity fields in report'
