import SwiftUI
import AppKit

struct FolderStudioView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var canny: StudioState
    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            Text("Pix2Pix Sequence").font(.largeTitle.bold())
            Text("Transform a video or numbered images into a consistent Pix2Pix sequence.").foregroundStyle(.secondary)
            HStack {
                Button("Choose Folder or Video…", action: state.chooseImageFolder)
                Text(state.folderURL?.lastPathComponent ?? "Drop a folder or video")
                Spacer()
                Text("\(state.folderFiles.count) images")
            }.disabled(state.isWorking)
            .padding(10)
            .background(Color.purple.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            .onDrop(of: ["public.file-url"], isTargeted: nil) { providers in
                guard !state.isWorking else { return false }
                return FileDrop.accept(providers) { state.loadImageFolder($0) }
            }
            Text("Drop an image folder or video onto the source bar above.").font(.caption).foregroundStyle(.secondary)
            GroupBox("Processing") {
                VStack(alignment: .leading, spacing: 14) {
                    if let source = state.folderURL, !VideoFrames.isFolder(source) {
                        HStack {
                            Text("Sample FPS")
                            TextField("FPS", value: $state.sequenceFPS, format: .number).frame(width: 65)
                            Text("Max frames")
                            TextField("Limit", value: $state.sequenceFrameLimit, format: .number).frame(width: 75)
                        }
                        Text("Samples from the start, up to the frame limit. Frames fit within 2048 px. Exports a silent PNG sequence.").font(.caption).foregroundStyle(.secondary)
                    }
                    Picker("Model", selection: $state.preset) {
                        ForEach(Pix2PixPreset.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Fit", selection: $state.keepWholeImage) {
                        Text("Center crop").tag(false)
                        Text("White borders · keep whole image").tag(true)
                    }.onChange(of: state.keepWholeImage) { _ in state.reprepareInput() }
                    Text("White borders go above and below landscape images, or beside portrait images.").font(.caption).foregroundStyle(.secondary)
                    Toggle("Apply Canny first · use current Canny settings", isOn: $state.folderUseCanny)
                    Picker("Finish", selection: $state.pixelArtEnabled) {
                        Text("Pixel Art · flat colors").tag(true)
                        Text("Native model texture").tag(false)
                    }
                    if state.pixelArtEnabled {
                        Picker("Pixel grid", selection: $state.pixelGrid) {
                            ForEach([32,64,128,256], id: \.self) { value in
                                Text("\(value) × \(value)").tag(value)
                            }
                        }
                        Picker("Palette", selection: $state.paletteLevels) {
                            ForEach([2,3,4,5], id: \.self) { value in
                                Text("\(value * value * value) fixed colors").tag(value)
                            }
                        }
                        Text("Locks the output to a visible pixel grid and flat colors. No dithering or blended edges. 64 × 64 with 64 colors is a good starting point.").font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("Keep neural junk", isOn: $state.keepNeuralJunk)
                    if !state.keepNeuralJunk {
                        HStack {
                            Text("Remove isolated speckles")
                            Slider(value: $state.cleanupStrength, in: 0...1)
                            Text(state.cleanupStrength, format: .percent.precision(.fractionLength(0)))
                        }
                        Text("Replaces isolated outlier pixels with a neighboring color. Preserves edges without blur. Cats works best with cat outlines.").font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("Stabilize consecutive frames", isOn: $state.temporalEnabled)
                    if state.temporalEnabled {
                        HStack {
                            Text("Consistency")
                            Slider(value: $state.temporalStrength, in: 0.1...0.95)
                            Text(state.temporalStrength, format: .percent.precision(.fractionLength(0)))
                        }
                        Text("Locks confident pixels to the motion-aligned previous frame without blending colors. Higher values hold more detail; may leave trails on ambiguous movement.").font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("Keep input / Canny images in an inputs subfolder", isOn: $state.folderKeepInputs)
                    Picker("Output size", selection: $state.exportSize) {
                        ForEach(ExportSize.allCases) { Text($0.label).tag($0) }
                    }
                }.padding(8).disabled(state.isWorking)
            }
            Toggle("Show input / Canny preview", isOn: $state.showFolderInput)
            HStack(spacing: 20) {
                if state.showFolderInput { preview("INPUT / CANNY", state.inputImage) }
                preview("PIX2PIX OUTPUT", state.outputImage)
            }.frame(height: 260)
            HStack {
                if state.folderRunning {
                    ProgressView(value: state.progress ?? 0).frame(width: 150)
                    Text("\(state.folderCompleted) frames generated")
                    Button("Stop", action: state.stopFolder)
                }
                if let folder = state.folderOutput {
                    Button("Show Output Folder") { NSWorkspace.shared.open(folder) }
                }
                Spacer()
                Button("Export Folder…") { state.exportImageFolder(parameters: canny.parameters) }
                    .buttonStyle(.borderedProminent).tint(.purple)
                    .disabled(state.isWorking || state.folderURL == nil)
            }
        }.padding(24)
        }
    }
    func preview(_ title: String, _ image: NSImage?) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary)
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor))
                if let image { Image(nsImage: image).resizable().scaledToFit().padding(12) }
                else { Image(systemName: "photo").font(.largeTitle).foregroundStyle(.tertiary) }
            }
        }.frame(maxWidth: .infinity)
    }
}
