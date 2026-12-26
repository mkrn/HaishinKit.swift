import AVFoundation
import Foundation
import Testing

@testable import HaishinKit

@Suite struct VideoCodecKeyFrameTests {
    /// 30 fps frames with real timestamps (the factory's have none).
    private func frame(_ index: Int) -> CMSampleBuffer? {
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_32BGRA, nil, &pixelBuffer)
        guard let pixelBuffer else { return nil }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
            memset(base, Int32(index * 8 % 256), CVPixelBufferGetDataSize(pixelBuffer))
        }
        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        var format: CMFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescriptionOut: &format)
        guard let format else { return nil }
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: CMTime(value: CMTimeValue(index + 1), timescale: 30),
            decodeTimeStamp: .invalid
        )
        var sampleBuffer: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sampleBuffer)
        return sampleBuffer
    }

    private func isKeyFrame(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[CFString: Any]],
              let first = attachments.first else {
            return true
        }
        return (first[kCMSampleAttachmentKey_NotSync] as? Bool) != true
    }

    /// Encodes 30 frames (1 s, keyframes every 2 s), asking for a keyframe before frame 15 when
    /// `request` is set; returns the output frame indexes that are keyframes.
    private func keyFrameIndexes(request: Bool) async throws -> [Int] {
        let codec = VideoCodec()
        var settings = VideoCodecSettings()
        settings.videoSize = CGSize(width: 320, height: 240)
        settings.maxKeyFrameIntervalDuration = 2
        codec.settings = settings
        let output = codec.outputStream
        codec.startRunning()
        let collector = Task { () -> [Bool] in
            var flags: [Bool] = []
            for await buffer in output {
                flags.append(isKeyFrame(buffer))
                if flags.count == 30 { break }
            }
            return flags
        }
        for index in 0..<30 {
            if request && index == 15 {
                codec.requestKeyFrame()
            }
            if let buffer = frame(index) {
                codec.append(buffer)
            }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        let flags = await withTaskGroup(of: [Bool]?.self) { group in
            group.addTask { await collector.value }
            group.addTask {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first ?? []
        }
        codec.stopRunning()
        return flags.enumerated().filter { $0.element }.map(\.offset)
    }

    @Test func requestedKeyFrameIsEncodedAsOne() async throws {
        let plain = try await keyFrameIndexes(request: false)
        let requested = try await keyFrameIndexes(request: true)
        #expect(plain == [0])
        #expect(requested == [0, 15])
    }
}
