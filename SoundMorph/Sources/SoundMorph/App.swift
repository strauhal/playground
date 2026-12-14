import AppKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

@main
struct SoundMorphApp: App {
    var body: some Scene {
        WindowGroup("Sound Morph") {
            MorphView()
                .frame(minWidth: 630, minHeight: 425)
                .task {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 690, height: 450)
    }
}

struct MorphView: View {
    @State private var start: Clip?
    @State private var end: Clip?
    @State private var result: RenderedAudio?
    @State private var format = OutputFormat.wav
    @State private var durationText = ""
    @State private var busy = false
    @State private var error: String?
    @State private var player: AVAudioPlayer?
    @State private var exported: URL?
    @State private var preview: URL?
    @State private var status = "Drop two audio files to begin."
    private let audioTypes: [UTType] = [.wav, .aiff, .mp3, .audio]

    private var duration: Double? {
        let text = durationText.trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(text) ?? Double(text.replacingOccurrences(of: ",", with: "."))
    }

    private var validDuration: Bool {
        durationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || duration.map { (0.01...600).contains($0) } == true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sound Morph").font(.system(size: 36, weight: .semibold))
                Text("Transform one sound into another. Uses the first 10 seconds of each file.")
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                input("Starting sound", icon: "waveform", clip: start, first: true)
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                input("Ending sound", icon: "waveform", clip: end, first: false)
            }
            HStack(spacing: 8) {
                Text("Output duration")
                TextField("Output duration", text: $durationText, prompt: Text("Auto"))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 80)
                    .disabled(busy)
                Text(validDuration ? "seconds · up to 600" : "Enter 0.01 to 600 seconds")
                    .foregroundStyle(validDuration ? Color.secondary : Color.red)
            }
            HStack(spacing: 12) {
                Button("Render Morph") { render() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(busy || start == nil || end == nil || !validDuration)
                if busy { ProgressView().controlSize(.small) }
                Spacer()
                Button("Play") {
                    do {
                        if let preview { try play(preview) }
                    } catch { self.error = error.localizedDescription }
                }.disabled(busy || preview == nil)
                Button("Stop") { player?.stop() }.disabled(player == nil)
                Picker("Format", selection: $format) {
                    ForEach(OutputFormat.allCases) { Text($0.rawValue.uppercased()).tag($0) }
                }.labelsHidden().fixedSize()
                Button("Export…") { save() }.disabled(busy || result == nil)
            }
            HStack {
                Text(status).foregroundStyle(.secondary)
                Spacer()
                if let exported {
                    Label(exported.lastPathComponent, systemImage: "arrow.up.document")
                        .lineLimit(1)
                        .onDrag { NSItemProvider(contentsOf: exported) ?? NSItemProvider(object: exported as NSURL) }
                        .help("Drag the exported audio file into Finder or another app.")
                }
            }
            .font(.callout)
        }
        .padding(28)
        .onDisappear { clearOutput() }
        .alert("Audio Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
    }

    private func input(_ title: String, icon: String, clip: Clip?, first: Bool) -> some View {
        Button {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = audioTypes
            if panel.runModal() == .OK, let url = panel.url { load(url, first: first) }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.title2).foregroundStyle(Color.accentColor)
                Text(title).font(.headline)
                Text(clip?.url.lastPathComponent ?? "Drop MP3, AIFF, or WAV").lineLimit(1)
                Text(clip.map { String(format: "%.2f s  ·  %g kHz  ·  %d ch", $0.duration, $0.rate / 1000, $0.channels) }
                     ?? "or click to browse")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .leading)
            .padding(.horizontal, 18)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.secondary.opacity(0.3), style: StrokeStyle(dash: [5, 4])) }
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .dropDestination(for: URL.self) { urls, _ in
            guard !busy, let url = urls.first, url.isFileURL else { return false }
            if urls.count == 2, urls[1].isFileURL {
                load(url, first: true)
                load(urls[1], first: false)
            } else {
                load(url, first: first)
            }
            return true
        }
    }

    private func load(_ url: URL, first: Bool) {
        do {
            let clip = try Clip(url)
            clearOutput()
            if first { start = clip } else { end = clip }
            status = start != nil && end != nil ? "Ready to render." : "Add the other sound."
        } catch { self.error = error.localizedDescription }
    }

    private func clearOutput() {
        player?.stop()
        player = nil
        if let preview { try? FileManager.default.removeItem(at: preview) }
        preview = nil
        result = nil
        exported = nil
    }

    private func render() {
        guard let start, let end, validDuration else { return }
        let requestedDuration = duration
        clearOutput()
        busy = true
        status = "Morphing the two sounds…"
        Task.detached(priority: .userInitiated) {
            do {
                let audio = try RenderedAudio.morph(start, end, duration: requestedDuration)
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
                try audio.export(to: url, format: .wav)
                await MainActor.run {
                    result = audio
                    preview = url
                    status = String(format: "%.2f s  ·  %g kHz  ·  %d ch", Double(audio.samples[0].count) / audio.rate,
                                    audio.rate / 1000, audio.samples.count)
                    busy = false
                }
            } catch {
                let message = error.localizedDescription
                await MainActor.run {
                    self.error = message
                    status = "Render failed."
                    busy = false
                }
            }
        }
    }

    private func play(_ url: URL) throws {
        player?.stop()
        let next = try AVAudioPlayer(contentsOf: url)
        player = next
        next.play()
    }

    private func save() {
        guard let result else { return }
        let selected = format
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: selected.rawValue) ?? .audio]
        panel.nameFieldStringValue = "Sound Morph.\(selected.rawValue)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        busy = true
        Task.detached(priority: .userInitiated) {
            do {
                try result.export(to: url, format: selected)
                await MainActor.run {
                    exported = url
                    busy = false
                }
            } catch {
                let message = error.localizedDescription
                await MainActor.run {
                    self.error = message
                    busy = false
                }
            }
        }
    }
}
