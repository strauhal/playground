import Accelerate
import AVFoundation

enum AudioError: LocalizedError {
    case invalid, conversion, encoding(String)
    var errorDescription: String? {
        switch self {
        case .invalid: return "Choose a readable, nonempty MP3, AIFF, or WAV file."
        case .conversion: return "The audio format could not be converted."
        case .encoding(let reason): return reason
        }
    }
}

enum OutputFormat: String, CaseIterable, Identifiable {
    case wav, aiff, mp3
    var id: String { rawValue }
}

struct Clip {
    let url: URL
    let rate: Double
    let channels: Int
    let bits: Int
    let floating: Bool
    let duration: Double

    init(_ url: URL) throws {
        guard ["wav", "wave", "aif", "aiff", "aifc", "mp3"].contains(url.pathExtension.lowercased()) else {
            throw AudioError.invalid
        }
        let file = try AVAudioFile(forReading: url)
        let format = file.fileFormat.streamDescription.pointee
        guard file.length > 0, format.mSampleRate > 0, format.mChannelsPerFrame > 0 else {
            throw AudioError.invalid
        }
        self.url = url
        rate = format.mSampleRate
        channels = Int(format.mChannelsPerFrame)
        let pcm = format.mFormatID == kAudioFormatLinearPCM
        bits = pcm ? Int(format.mBitsPerChannel) : 0
        floating = pcm && format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        duration = Double(file.length) / rate
    }

    func read(at targetRate: Double) throws -> [[Float]] {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frames = min(file.length, AVAudioFramePosition(rate * 10))
        guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(frames)) else {
            throw AudioError.conversion
        }
        try file.read(into: input)
        var buffer = input
        if rate != targetRate {
            guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: targetRate,
                                             channels: AVAudioChannelCount(channels), interleaved: false),
                  let converter = AVAudioConverter(from: input.format, to: format),
                  let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity:
                    AVAudioFrameCount(ceil(Double(input.frameLength) * targetRate / rate) + 64))
            else { throw AudioError.conversion }
            converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue
            var supplied = false
            var error: NSError?
            let status = converter.convert(to: output, error: &error) { _, status in
                status.pointee = supplied ? .endOfStream : .haveData
                if supplied { return nil }
                supplied = true
                return input
            }
            if let error { throw error }
            guard status != .error else { throw AudioError.conversion }
            buffer = output
        }
        guard let data = buffer.floatChannelData, buffer.frameLength > 0 else { throw AudioError.invalid }
        return (0..<channels).map { Array(UnsafeBufferPointer(start: data[$0], count: Int(buffer.frameLength))) }
    }
}

struct RenderedAudio {
    let samples: [[Float]]
    let rate: Double
    let bits: Int
    let floating: Bool

    static func morph(_ first: Clip, _ second: Clip, duration: Double? = nil) throws -> Self {
        let rate = max(first.rate, second.rate)
        let a = trimPadding(try first.read(at: rate), rate: rate)
        let b = trimPadding(try second.read(at: rate), rate: rate)
        let count = duration.map { Int(($0 * rate).rounded()) } ?? max(a[0].count, b[0].count)
        let silenceA = [Float](repeating: 0, count: a[0].count)
        let silenceB = [Float](repeating: 0, count: b[0].count)
        let fft = try SpectralMorph(sampleRate: rate)
        var samples = (0..<max(a.count, b.count)).map { channel in
            fft.render(a.count == 1 ? a[0] : channel < a.count ? a[channel] : silenceA,
                       b.count == 1 ? b[0] : channel < b.count ? b[channel] : silenceB, count: count)
        }
        let peak = samples.reduce(Float.zero) { max($0, vDSP.maximumMagnitude($1)) }
        if peak > 0.99 {
            for channel in samples.indices {
                samples[channel] = vDSP.multiply(0.99 / peak, samples[channel])
            }
        }
        let bits = max(first.bits, second.bits)
        return Self(samples: samples, rate: rate, bits: bits == 0 ? 24 : bits,
                    floating: first.floating || second.floating)
    }

    private static func trimPadding(_ channels: [[Float]], rate: Double) -> [[Float]] {
        let peak = channels.reduce(Float.zero) { max($0, vDSP.maximumMagnitude($1)) }
        guard peak > 0 else { return channels }
        let threshold = peak * 0.001
        let first = channels.compactMap { $0.firstIndex { abs($0) >= threshold } }.min() ?? 0
        let last = channels.compactMap { $0.lastIndex { abs($0) >= threshold } }.max() ?? channels[0].count - 1
        let padding = Int(rate * 0.05)
        let lower = max(0, first - padding)
        let upper = min(channels[0].count, last + padding + 1)
        guard lower > 0 || upper < channels[0].count else { return channels }
        return channels.map { Array($0[lower..<upper]) }
    }

    func export(to url: URL, format: OutputFormat) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let staged = folder.appendingPathComponent("Morph.\(format.rawValue)")
        if format == .mp3 {
            guard let encoder = Bundle.main.url(forResource: "lame", withExtension: nil) else {
                throw AudioError.encoding("MP3 export requires the bundled encoder. Launch the app built with build-app.sh.")
            }
            let pcm = folder.appendingPathComponent("Input.wav")
            let input = Self(samples: samples.count > 2 ? stereoMix() : samples, rate: rate, bits: 24, floating: false)
            try input.writePCM(to: pcm, format: .wav)
            let targetRate = [8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000]
                .min { abs(Double($0) - rate) < abs(Double($1) - rate) } ?? 48000
            let process = Process()
            process.executableURL = encoder
            process.arguments = ["--silent", "-V", "0", "--resample", String(targetRate), pcm.path, staged.path]
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw AudioError.encoding("The MP3 encoder could not write this file.")
            }
        } else {
            try writePCM(to: staged, format: format)
        }
        let manager = FileManager.default
        if manager.fileExists(atPath: url.path) {
            _ = try manager.replaceItemAt(url, withItemAt: staged)
        } else {
            try manager.moveItem(at: staged, to: url)
        }
    }

    private func stereoMix() -> [[Float]] {
        (0..<2).map { side in
            let group = Array(stride(from: side, to: samples.count, by: 2))
            let sum = group.reduce([Float](repeating: 0, count: samples[0].count)) { vDSP.add($0, samples[$1]) }
            return vDSP.multiply(1 / Float(group.count), sum)
        }
    }

    private func writePCM(to url: URL, format: OutputFormat) throws {
        let useFloat = floating && format == .wav
        let depth = useFloat ? (bits > 32 ? 64 : 32) : ([8, 16, 24, 32].first { $0 >= bits } ?? 32)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: rate,
            AVNumberOfChannelsKey: samples.count,
            AVLinearPCMBitDepthKey: depth,
            AVLinearPCMIsFloatKey: useFloat,
            AVLinearPCMIsBigEndianKey: format == .aiff,
            AVLinearPCMIsNonInterleaved: false
        ]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let blockSize = 65_536
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(blockSize)),
              let channels = buffer.floatChannelData else { throw AudioError.conversion }
        for offset in stride(from: 0, to: samples[0].count, by: blockSize) {
            let frames = min(blockSize, samples[0].count - offset)
            buffer.frameLength = AVAudioFrameCount(frames)
            for index in samples.indices {
                samples[index].withUnsafeBufferPointer { source in
                    if let address = source.baseAddress {
                        channels[index].update(from: address + offset, count: frames)
                    }
                }
            }
            try file.write(from: buffer)
        }
    }
}
