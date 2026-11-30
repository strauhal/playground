import SwiftUI
import UniformTypeIdentifiers

@main struct CannyStudioApp: App {
    @StateObject var state = StudioState()
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(state).frame(minWidth: 1000,minHeight: 700)
        }.windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) { Button("Open Media…",action: state.choose).keyboardShortcut("o").disabled(state.busy) }
            CommandGroup(after: .importExport) {
                Button("Export Current Frame…") { state.export(sequence: false) }.keyboardShortcut("e").disabled(state.url == nil || state.busy)
            }
        }
    }
}
struct ContentView: View {
    var body: some View {
        TabView {
            EdgeView().tabItem { Label("Canny",systemImage: "viewfinder") }
            ImageToolsView(slice: false).tabItem { Label("Grid",systemImage: "square.grid.3x3") }
            ImageToolsView(slice: true).tabItem { Label("Slice",systemImage: "square.split.2x2") }
        }.padding(.top, 8)
    }
}
struct EdgeView: View {
    @EnvironmentObject var s: StudioState
    @State private var targeted = false
    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading,spacing: 18) {
                Label("Canny Studio",systemImage: "square.stack.3d.up").font(.title2.bold())
                Text("EDGE DETECTION WORKSPACE").font(.caption2).foregroundStyle(.secondary)
                Button(action: s.choose) { Label("Open Image or Video…",systemImage: "plus") }.disabled(s.busy)
                if let url = s.url { Label(url.lastPathComponent,systemImage: "doc").font(.caption).lineLimit(2) }
                Divider()
                ScrollView {
                    VStack(alignment: .leading,spacing: 18) {
                        Text("PARAMETERS").font(.caption.bold()).foregroundStyle(.secondary)
                        Menu("Apply Preset") {
                            Button("Balanced") { s.parameters = Parameters() }
                            Button("Fine Detail") { s.parameters = Parameters(low: 20,high: 60,blur: 1) }
                            Button("Bold Contours") { s.parameters = Parameters(low: 90,high: 220,blur: 7) }
                            Button("Ink on Paper") { s.parameters = Parameters(low: 50,high: 150,blur: 3,invert: true) }
                        }
                        control("Low threshold",value: Binding(get: { s.parameters.low },set: { s.parameters.low = min($0,s.parameters.high) }),range: 0...500)
                        control("High threshold",value: Binding(get: { s.parameters.high },set: { s.parameters.high = max($0,s.parameters.low) }),range: 0...500)
                        control("Gaussian blur",value: $s.parameters.blur,range: 1...21,step: 2)
                        control("Edge thickness",value: $s.parameters.thickness,range: 1...20)
                        control("Original blend",value: $s.parameters.blend,range: 0...1,step: 0.01,percent: true)
                        Picker("Aperture",selection: $s.parameters.aperture) { ForEach([3,5,7],id: \.self) { Text("\($0)").tag($0) } }.pickerStyle(.segmented)
                        Toggle("L2 gradient",isOn: $s.parameters.l2)
                        Toggle("Invert output",isOn: $s.parameters.invert)
                        Button("Reset Parameters") { s.parameters = Parameters() }
                        Divider()
                        Text("EXPORT").font(.caption.bold()).foregroundStyle(.secondary)
                        if s.duration > 0 {
                            HStack { Text("Sample FPS"); TextField("FPS",value: $s.fps,format: .number).frame(width: 65).onChange(of: s.fps) { value in s.fps = value.isFinite ? min(240,max(1,value)) : 30 } }
                            Text("\(s.frames) frames · preview-matched resolution").font(.caption).foregroundStyle(.secondary)
                        }
                        Button("Save Current PNG…") { s.export(sequence: false) }.disabled(s.url == nil)
                        if s.duration > 0 { Button("Export PNG Sequence…") { s.export(sequence: true) }.buttonStyle(.borderedProminent).tint(.purple) }
                    }.disabled(s.busy)
                }
                Spacer(minLength: 0)
                Divider()
                HStack { Circle().fill(s.busy ? .orange : .green).frame(width: 7,height: 7); Text(s.status).font(.caption).foregroundStyle(.secondary) }
                if s.busy { ProgressView(value: s.progress); Button("Cancel Export",action: s.cancel) }
                if let output = s.output { Button("Show Export in Finder") { NSWorkspace.shared.activateFileViewerSelecting([output]) } }
            }.padding(18).navigationSplitViewColumnWidth(min: 250,ideal: 280,max: 320)
        } detail: {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading,spacing: 4) {
                        Text("Edge Studio").font(.title2.bold())
                        Text("Find the structure beneath the image.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Label("On-device",systemImage: "checkmark.shield").font(.caption).padding(8).background(.purple.opacity(0.08),in: Capsule())
                }.padding(22)
                Divider()
                HStack(spacing: 18) {
                    imageCard("SOURCE",image: s.source,icon: "photo.on.rectangle.angled",description: "Drop an image or video")
                    Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                    imageCard("CANNY OUTPUT",image: s.result,icon: "viewfinder",description: "Your edges appear here")
                }.padding(22).frame(maxHeight: .infinity).background(Color(nsColor: .underPageBackgroundColor))
                .overlay { if targeted { RoundedRectangle(cornerRadius: 16).stroke(.purple,lineWidth: 3).padding(10) } }
                .onDrop(of: [UTType.fileURL.identifier],isTargeted: $targeted) { providers in
                    guard !s.busy, let item = providers.first else { return false }
                    _ = item.loadObject(ofClass: URL.self) { url,_ in if let url { Task { @MainActor in s.load(url) } } }; return true
                }
                Divider()
                HStack(spacing: 14) {
                    Button(action: s.togglePlay) { Image(systemName: s.playing ? "pause.fill" : "play.fill") }.disabled(s.duration == 0 || s.busy)
                    Slider(value: $s.position,in: 0...max(0.001,s.duration - 1/s.fps)).disabled(s.duration == 0 || s.busy)
                    Text(String(format: "%.2fs / %.2fs",s.position,s.duration)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }.padding(18)
                Text("Exports use the same processing size as the preview (up to 1100 px).").font(.caption2).foregroundStyle(.tertiary).padding(.bottom,12)
            }
        }.tint(.purple)
        .alert("Canny Studio",isPresented: Binding(get: { s.error != nil },set: { if !$0 { s.error = nil } })) { Button("OK",role: .cancel) {} } message: { Text(s.error ?? "") }
    }
    func control(_ title: String,value: Binding<Double>,range: ClosedRange<Double>,step: Double = 1,percent: Bool = false) -> some View {
        VStack(spacing: 7) {
            HStack { Text(title).font(.caption); Spacer(); Text("\(Int(value.wrappedValue * (percent ? 100 : 1)))\(percent ? "%" : "")").font(.caption.monospacedDigit()).foregroundStyle(.purple) }
            Slider(value: value,in: range,step: step)
        }
    }
    func imageCard(_ title: String,image: NSImage?,icon: String,description: String) -> some View {
        VStack(alignment: .leading,spacing: 12) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor))
                if let image { Image(nsImage: image).resizable().scaledToFit().padding(8) }
                else { VStack(spacing: 12) { Image(systemName: icon).font(.system(size: 42)).foregroundStyle(.purple); Text(description).font(.headline); Text("PNG, JPEG, TIFF · MOV, MP4 and compatible video").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center); Button("Choose Media…",action: s.choose).disabled(s.busy) }.padding() }
            }
        }.padding(16).frame(maxWidth: .infinity,maxHeight: .infinity).background(.background,in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(.quaternary))
    }
}
