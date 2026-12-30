# What USB power can tell you

**USB power · Unknown** means this app cannot establish how the selected camera is powered. If macOS reports USB transport, the detail says so. A camera can send video while using its battery, drawing power from a hub, or drawing power from a Mac and still discharging.

| Evidence | Allowed wording | Limit |
| --- | --- | --- |
| No data, hub of uncertain origin or ambiguous device match | Unknown | No attribution to a Mac port |
| AVFoundation reports USB transport | Unknown, USB video transport reported | Identifies the link only |
| Independently matched port budget | Available, port capacity | A ceiling, not current flow |
| Matched configuration descriptor | Reported, declared maximum | Device declaration |
| Matched USB PD contract | Reported, contract voltage and current | Negotiated limit, no charging proof |

CamPreflight currently uses only the first two rows for real inputs. The remaining cases exercise the classification rules with synthetic fixtures. No device registry enumeration or port claims run in the app.

Apple documents [transportType](https://developer.apple.com/documentation/avfoundation/avcapturedevice/transporttype) and [uniqueID](https://developer.apple.com/documentation/avfoundation/avcapturedevice/uniqueid). The identifier is opaque. We found no documented, general conversion to a particular USB service. Matching by name, parsing undocumented IDs or picking the only connected camera could misattribute a hub or another device.

[IOKit’s USB device interface](https://developer.apple.com/documentation/iokit/iousbdeviceinterface) includes GetDeviceBusPowerAvailable. The SDK header IOKit/usb/IOUSBLib.h describes available power in 2 mA increments. [Apple’s USB overview](https://developer.apple.com/library/archive/documentation/DeviceDrivers/Conceptual/USBBook/USBOverview/USBOverview.html) describes configuration selection against a budget. [IOUSBHostDevice](https://developer.apple.com/documentation/iousbhost/iousbhostdevice) provides descriptor and device-control APIs. None of those facts establishes actual per-camera current, acceptance of a particular PD contract or battery charging. The app does not open, claim, reconfigure or reset USB services.

For the [EOS R50 V](https://cam.start.canon/en/C021/manual/html/UG-07_Network_0260.html), inspect the camera’s Power over USB setting and battery indication. For a direct draw measurement use a suitable data- and PD-compatible inline meter on the camera side of any hub. That measures cable power, which can run the camera without charging the battery.
