import Foundation
import AVFoundation

/// Joins the separate video and audio files YouTube serves into one MP4 with AVFoundation,
/// for Macs without ffmpeg. Streams are copied as-is (no re-encoding).
enum StreamMerger {
    struct MergeError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// yt-dlp selector: one H.264 video file and one AAC audio file, downloaded separately.
    /// Falls back to a single file that already has sound, never to a silent one.
    static func formatSelector(quality: String) -> String {
        let video = "bv[vcodec^=avc1][ext=mp4][protocol=https][height<=\(quality)]/b[ext=mp4][height<=\(quality)]/b[ext=mp4]"
        return "(\(video)),(ba[ext=m4a][protocol=https])"
    }

    /// Merges the files yt-dlp left in `workDir` and returns the finished file in `outputDir`.
    static func merge(workDir: URL, outputDir: URL) async throws -> URL {
        let files = try FileManager.default.contentsOfDirectory(at: workDir, includingPropertiesForKeys: nil)
        var video: (url: URL, asset: AVURLAsset, track: AVAssetTrack)?
        var audio: (asset: AVURLAsset, track: AVAssetTrack)?
        for url in files {
            let asset = AVURLAsset(url: url)
            let videoTrack = try? await asset.loadTracks(withMediaType: .video).first
            let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first
            if let videoTrack { video = (url, asset, videoTrack) }
            // Prefer the dedicated audio file over the sound inside a combined file.
            if let audioTrack, audio == nil || videoTrack == nil { audio = (asset, audioTrack) }
        }
        guard let video else { throw MergeError(message: "Không tìm thấy luồng hình phù hợp cho video này") }
        guard let audio else { throw MergeError(message: "Không tìm thấy luồng âm thanh phù hợp cho video này") }

        let composition = AVMutableComposition()
        for (asset, track, type) in [(video.asset, video.track, AVMediaType.video), (audio.asset, audio.track, .audio)] {
            guard let target = composition.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw MergeError(message: "Không ghép được hình và tiếng")
            }
            let declared = try await track.load(.timeRange)
            let end = try mediaEnd(of: track, in: asset)
            let range = CMTimeRange(start: declared.start, end: CMTimeMinimum(declared.end, end))
            try target.insertTimeRange(range, of: track, at: range.start)
            if type == .video { target.preferredTransform = try await track.load(.preferredTransform) }
        }

        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw MergeError(message: "Không ghép được hình và tiếng")
        }
        let merged = workDir.appendingPathComponent("merged-output.mp4")
        export.outputURL = merged
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = true
        await export.export()
        guard export.status == .completed else {
            throw export.error ?? MergeError(message: "Không ghép được hình và tiếng")
        }

        // "Title.f137.mp4" -> "Title"
        let title = video.url.deletingPathExtension().deletingPathExtension().lastPathComponent
        let destination = await availableURL(title: title, in: outputDir)
        if FileManager.default.fileExists(atPath: destination.path) {
            _ = try FileManager.default.replaceItemAt(destination, withItemAt: merged)
        } else {
            try FileManager.default.moveItem(at: merged, to: destination)
        }
        return destination
    }

    /// Where the samples really end. AVFoundation reports twice the real duration for YouTube's
    /// fragmented files, which would leave a frozen picture after the video finishes.
    /// Empty marker buffers carry that wrong time too, so only buffers with samples count.
    private static func mediaEnd(of track: AVAssetTrack, in asset: AVAsset) throws -> CMTime {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? MergeError(message: "Không đọc được tệp đã tải") }
        var end = CMTime.zero
        while let sample = output.copyNextSampleBuffer() {
            let start = CMSampleBufferGetOutputPresentationTimeStamp(sample)
            guard CMSampleBufferGetNumSamples(sample) > 0, start.isNumeric else { continue }
            let duration = CMSampleBufferGetDuration(sample)
            end = CMTimeMaximum(end, duration.isNumeric ? start + duration : start)
        }
        guard reader.status == .completed, end > .zero else {
            throw reader.error ?? MergeError(message: "Không đọc được tệp đã tải")
        }
        return end
    }

    /// Reuses the name of a silent file left by an older version; otherwise never overwrites.
    private static func availableURL(title: String, in dir: URL) async -> URL {
        var url = dir.appendingPathComponent("\(title).mp4")
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            if let tracks = try? await AVURLAsset(url: url).load(.tracks),
               !tracks.isEmpty, !tracks.contains(where: { $0.mediaType == .audio }) {
                return url
            }
            url = dir.appendingPathComponent("\(title) (\(n)).mp4")
            n += 1
        }
        return url
    }
}
