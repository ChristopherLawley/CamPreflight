import Testing
import AVFoundation
import PreflightCore
@testable import CameraKit

/// A blank in-memory pixel buffer. No image is encoded, saved or loaded.
private func fixture() throws -> CMSampleBuffer {
    var pixel: CVPixelBuffer?
    let result = CVPixelBufferCreate(kCFAllocatorDefault, 64, 48, kCVPixelFormatType_32BGRA, nil, &pixel)
    try #require(result == kCVReturnSuccess)
    let image = try #require(pixel)
    var format: CMVideoFormatDescription?
    let described = CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                                                imageBuffer: image, formatDescriptionOut: &format)
    try #require(described == noErr)
    let description = try #require(format)
    var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 30),
                                    presentationTimeStamp: CMTime(value: 45, timescale: 30),
                                    decodeTimeStamp: .invalid)
    var sample: CMSampleBuffer?
    let made = CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: image,
                                                        formatDescription: description, sampleTiming: &timing,
                                                        sampleBufferOut: &sample)
    try #require(made == noErr)
    return try #require(sample)
}

@Test func realCallbackMetadata() throws {
    let buffer = try fixture()
    if case .frame(let size, let pts) = Metadata.read(buffer) {
        #expect(size == Size(64, 48) && pts == 1.5)
    } else { Issue.record("Expected dimensions and timestamp") }
    CMSampleBufferInvalidate(buffer)
    if case .invalid = Metadata.read(buffer) {} else { Issue.record("Invalid buffer accepted") }
}

@Test func nativeDropAttachment() throws {
    let buffer = try fixture()
    if case .drop(false) = Metadata.drop(buffer) {} else { Issue.record("Unknown drop misclassified") }
    CMSetAttachment(buffer, key: kCMSampleBufferAttachmentKey_DroppedFrameReason,
                    value: kCMSampleBufferDroppedFrameReason_Discontinuity, attachmentMode: kCMAttachmentMode_ShouldNotPropagate)
    if case .drop(true) = Metadata.drop(buffer) {} else { Issue.record("Missing discontinuity") }
}
