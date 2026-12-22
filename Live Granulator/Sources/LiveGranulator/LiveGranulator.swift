import AppKit
import CoreAudio
import SwiftUI

private let canvasColor = Color(.sRGB, red: 0, green: 0, blue: 1)
private let panel = canvasColor
private let lineColor = Color.white.opacity(0.45)
private let ink = Color.white
private let dim = Color.white

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let url = Bundle.main.url(forResource: "BlueSquare", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct LiveGranulatorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var audio = AudioController()

    var body: some Scene {
        WindowGroup {
            GranulatorView(audio: audio)
                .frame(minWidth: 920, minHeight: 735)
                .font(.custom("Times New Roman", size: 15))
                .foregroundStyle(.white)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1024, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

private struct GranulatorView: View {
    @ObservedObject var audio: AudioController

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                header
                routing
                display
                InstrumentPanel(audio: audio, layer: audio.layer)
                section("signal · input, wet mix and output are global") {
                    HStack(spacing: 18) {
                        ForEach(audio.signalControls, id: \.control.id) { model in
                            SignalSlider(model: model)
                        }
                    }
                }
                .id(audio.selected)
                HStack {
                    Text(audio.message?.lowercased() ?? "use headphones for microphone monitoring.")
                        .foregroundStyle(audio.message == nil ? dim : Color.white)
                    Spacer(minLength: 16)
                    Button("reset controls") { audio.reset() }
                        .buttonStyle(.link)
                        .tint(dim)
                }
                .font(.custom("Times New Roman", size: 13))
            }
            .frame(maxWidth: 1120)
            .padding(.horizontal, 26)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(canvasColor.ignoresSafeArea())
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("live granulator")
                    .font(.custom("Times New Roman", size: 36))
                    .tracking(-0.6)
                Text(audio.frozen ? "frozen · wet only" : "live input · stereo grains")
                    .font(.custom("Times New Roman", size: 13))
                    .foregroundStyle(dim)
            }
            Spacer()
            SignalSlider(model: audio.layer.value("limit")).frame(width: 146).id(audio.selected)
            SwitchControl(model: audio.layer.value("target"), title: "target")
                .help("on sets density automatically to maintain polyphony · off uses it as a ceiling")
            Button { audio.frozen.toggle() } label: {
                Label(audio.frozen ? "resume live" : "freeze", systemImage: "snowflake")
            }
            .buttonStyle(ConsoleButton(selected: audio.frozen))
            .disabled(!audio.running)
            .keyboardShortcut("f", modifiers: [])
            Button { audio.muted.toggle() } label: {
                Label(audio.muted ? "unmute" : "mute", systemImage: audio.muted ? "speaker.slash" : "speaker.wave.2")
            }
            .buttonStyle(ConsoleButton(selected: audio.muted))
            .keyboardShortcut("m", modifiers: [])
            Button { audio.toggle() } label: {
                Label(audio.busy ? "switching…" : audio.running ? "stop audio" : "start audio",
                      systemImage: audio.running ? "stop.fill" : "play.fill")
            }
            .buttonStyle(ConsoleButton(selected: true))
            .disabled(audio.busy)
            .keyboardShortcut(.space, modifiers: [])
        }
    }

    private var routing: some View {
        HStack(spacing: 20) {
            deviceMenu("audio input", selection: Binding(get: { audio.inputID }, set: audio.selectInput),
                       devices: audio.devices.inputs, defaultID: audio.devices.defaultInput)
            deviceMenu("audio output", selection: Binding(get: { audio.outputID }, set: audio.selectOutput),
                       devices: audio.devices.outputs, defaultID: audio.devices.defaultOutput)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(panel, in: RoundedRectangle(cornerRadius: 0))
        .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(lineColor))
        .disabled(audio.busy)
    }

    private func deviceMenu(_ title: String, selection: Binding<AudioDeviceID>,
                            devices: [AudioDevice], defaultID: AudioDeviceID) -> some View {
        let defaultName = devices.first { $0.id == defaultID }?.name
        return HStack(spacing: 10) {
            Text(title).font(.custom("Times New Roman", size: 14))
            Picker(title, selection: selection) {
                Text(defaultName.map { "system default (\($0.lowercased()))" } ?? "system default").tag(AudioDeviceID(0))
                ForEach(devices) { device in Text(device.name.lowercased()).tag(device.id) }
            }
            .labelsHidden()
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
    }

    private var display: some View {
        LiveDisplay(audio: audio)
            .frame(height: 150)
            .background(panel, in: RoundedRectangle(cornerRadius: 0))
            .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(lineColor))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.custom("Times New Roman", size: 16))
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel, in: RoundedRectangle(cornerRadius: 0))
        .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(lineColor))
    }

}

private enum Page: String, CaseIterable {
    case grains, time, pitch, texture, space, matrix, motion
}

private struct SwitchControl: View {
    @ObservedObject var model: ControlValue
    var title: String? = nil

    var body: some View {
        Button(title ?? model.control.name) { model.set(model.value == 0 ? 1 : 0) }
            .buttonStyle(ConsoleButton(selected: model.value > 0))
    }
}

private struct Choice: View {
    @ObservedObject var model: ControlValue
    let names: [String]

    var body: some View {
        Picker(model.control.name, selection: Binding(get: { Int(model.value) }, set: { model.set(Double($0)) })) {
            ForEach(names.indices, id: \.self) { i in Text(names[i]).tag(i) }
        }
    }
}

private struct InstrumentPanel: View {
    @ObservedObject var audio: AudioController
    @ObservedObject var layer: Layer
    @State private var page = Page.grains
    private let letters = ["a","b","c","d"]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Menu("patch · " + audio.patch) {
                    Section("lush") {
                        ForEach(AudioController.lush, id: \.name) { sound in
                            Button(sound.name) { audio.load(sound.name) }
                        }
                    }
                    Section("originals") {
                        ForEach(AudioController.originals, id: \.self) { name in
                            Button(name) { audio.load(name) }
                        }
                    }
                    Section("explorations") {
                        ForEach(AudioController.performances, id: \.name) { sound in
                            Button(sound.name) { audio.load(sound.name) }
                        }
                    }
                }
                .frame(width: 186)
                ForEach(0..<4, id: \.self) { i in
                    LayerButton(audio: audio, enabled: audio.layers[i].value("enabled"), index: i)
                }
                Spacer(minLength: 4)
                SwitchControl(model: layer.value("enabled"), title: "on")
                SignalSlider(model: layer.value("level")).frame(width: 145).id(layer.index)
            }
            HStack(spacing: 0) {
                ForEach(Page.allCases, id: \.self) { tab in
                    Button { page = tab } label: {
                        Text(tab.rawValue).frame(maxWidth: .infinity).frame(height: 28)
                            .foregroundStyle(page == tab ? canvasColor : ink)
                            .background(page == tab ? ink : canvasColor)
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay(Rectangle().strokeBorder(lineColor))
            editor.id(layer.index).frame(maxWidth: .infinity, minHeight: 145, alignment: .center)
        }
        .padding(12)
        .overlay(Rectangle().strokeBorder(lineColor))
    }

    private func knobs(_ list: [Control]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 8) {
            ForEach(layer.controls(list), id: \.control.id) { model in GrainKnob(model: model) }
        }
    }

    @ViewBuilder private var editor: some View {
        switch page {
        case .grains:
            GrainBank(layer: layer, target: layer.value("target"))
        case .time:
            VStack(spacing: 12) {
                knobs(Control.time)
                Text("drag the waveform to scrub · stutter takes priority over stretch · zero decay holds indefinitely")
            }
        case .pitch:
            VStack(spacing: 12) {
                HStack(spacing: 18) {
                    Choice(model: layer.value("chord"), names: ["single","octaves","fifths","major","minor"])
                    Choice(model: layer.value("scale"), names: ["free","chromatic","major","minor","pentatonic"])
                }
                knobs([Control.grains[4], Control.grains[5]] + Array(Control.harmony.suffix(2)))
            }
        case .texture:
            VStack(spacing: 12) {
                knobs(Array(Control.texture.prefix(4)))
                HStack {
                    SwitchControl(model: layer.value("spectral"))
                    Text("hold the current spectrum · erosion gradually changes this layer’s buffer")
                }
            }
        case .space:
            VStack(spacing: 12) {
                HStack(spacing: 18) {
                    Choice(model: layer.value("channel"), names: ["stereo cloud","left only","right only"])
                    Text("use two layers for independent left and right processing")
                }
                knobs([Control.grains[6]] + Array(Control.space.prefix(2)) + [Control.grains[3]])
            }
        case .matrix:
            VStack(spacing: 12) {
                Text("returns into layer " + letters[layer.index] + " · each knob adds a source to this layer’s recording")
                knobs(Control.returns)
                Text("feedback adds a local return · freeze stops writes · return pitch is under pitch")
            }
        case .motion:
            MotionPanel(layer: layer)
        }
    }
}

private struct GrainBank: View {
    let layer: Layer
    @ObservedObject var target: ControlValue

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 8) {
            ForEach(layer.controls(Control.grains), id: \.control.id) { model in
                GrainKnob(model: model)
                    .disabled(model.control.id == "density" && target.value > 0)
                    .opacity(model.control.id == "density" && target.value > 0 ? 0.45 : 1)
            }
        }
    }
}

private struct LayerButton: View {
    @ObservedObject var audio: AudioController
    @ObservedObject var enabled: ControlValue
    let index: Int

    var body: some View {
        Button { audio.selected = index } label: {
            HStack(spacing: 6) {
                Circle().strokeBorder(lineWidth: 1).background(Circle().fill(enabled.value > 0 ? (audio.selected == index ? canvasColor : ink) : .clear))
                    .frame(width: 7, height: 7)
                Text(["a","b","c","d"][index])
            }
        }
        .buttonStyle(ConsoleButton(selected: audio.selected == index))
        .help("select layer, then toggle on to hear it")
    }
}

private struct MotionPanel: View {
    @ObservedObject var layer: Layer
    var body: some View {
        HStack(spacing: 16) {
            GeometryReader { geo in
                ZStack {
                    Rectangle().strokeBorder(lineColor)
                    Rectangle().fill(lineColor).frame(height: 1)
                    Rectangle().fill(lineColor).frame(width: 1)
                    Circle().fill(ink).frame(width: 10, height: 10)
                        .position(x: layer.point.x * geo.size.width, y: (1 - layer.point.y) * geo.size.height)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    layer.point = CGPoint(x: min(1, max(0, event.location.x / geo.size.width)),
                                          y: min(1, max(0, 1 - event.location.y / geo.size.height)))
                })
            }
            .frame(width: 145, height: 145)
            VStack(spacing: 4) {
                HStack {
                    Text("source → destination · depth in % · rate in hz or midi cc")
                    Spacer()
                    Button("+ route") { layer.routes.append(Route()) }
                }
                ScrollView {
                    VStack(spacing: 5) {
                        if layer.routes.isEmpty {
                            Button("map pad to pitch and lookback") {
                                layer.routes = [Route(.x,"pitch",25), Route(.y,"position",-10)]
                            }.padding(.top, 22)
                        }
                        ForEach(layer.routes) { route in
                            RouteRow(route: route) { layer.routes.removeAll { $0.id == route.id } }
                        }
                    }
                }.frame(height: 110)
            }
        }
    }
}

private struct RouteRow: View {
    @ObservedObject var route: Route
    let remove: () -> Void
    var body: some View {
        HStack {
            Picker("source", selection: $route.source) {
                ForEach(Source.allCases, id: \.self) { source in Text(source.rawValue).tag(source) }
            }
            Picker("destination", selection: $route.destinationID) {
                ForEach(Control.destinations) { control in Text(control.name).tag(control.id) }
            }
            TextField("depth", value: $route.depth, format: .number).frame(width: 58)
                .onChange(of: route.depth) { route.depth = min(100, max(-100, $0)) }
            if route.source == .midi {
                TextField("cc", value: $route.cc, format: .number).frame(width: 52)
                    .onChange(of: route.cc) { route.cc = min(127, max(0, $0)) }
            } else {
                TextField("rate", value: $route.rate, format: .number).frame(width: 52)
                    .disabled([.x,.y,.frequency,.amplitude].contains(route.source))
                    .onChange(of: route.rate) { route.rate = min(15, max(0.01, $0)) }
            }
            Button("−", action: remove).help("remove route")
        }
        .labelsHidden()
    }
}

private struct GrainKnob: View {
    @ObservedObject var model: ControlValue

    var body: some View {
        Knob(control: model.control, value: Binding(get: { model.value }, set: model.set))
    }
}

private struct SignalSlider: View {
    @ObservedObject var model: ControlValue

    var body: some View {
        let control = model.control
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(control.name).font(.custom("Times New Roman", size: 14))
                Spacer(minLength: 2)
                ValueEntry(control: control, value: Binding(get: { model.value }, set: model.set), compact: true)
            }
            DirectSlider(model: model)
                .frame(maxWidth: .infinity)
                .frame(height: 20)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ValueEntry: View {
    let control: Control
    @Binding var value: Double
    let compact: Bool
    @State private var draft = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField(control.name, text: $draft)
        .onAppear { draft = control.display(value) }
        .onChange(of: value) { number in
            if !editing { draft = control.display(number) }
        }
        .textFieldStyle(.plain)
        .font(.custom("Times New Roman", size: compact ? 13 : 15))
        .foregroundStyle(ink)
        .multilineTextAlignment(compact ? .trailing : .leading)
        .frame(width: compact ? 58 : 78, height: 18)
        .focused($editing)
        .background(editing ? ink.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 3))
        .onChange(of: editing) { active in
            if active {
                draft = value.formatted(.number.grouping(.never).precision(.fractionLength(control.step < 1 ? 1 : 0)))
                DispatchQueue.main.async {
                    guard editing, let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
                    editor.selectAll(nil)
                }
            } else {
                commit()
                draft = control.display(value)
            }
        }
        .onSubmit {
            commit()
            editing = false
        }
        .onExitCommand {
            draft = ""
            editing = false
        }
        .help("enter \(control.name) from \(control.display(control.range.lowerBound)) to \(control.display(control.range.upperBound))")
    }

    private func commit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: ".")
        guard let number = Double(text), number.isFinite else { return }
        let bounded = min(control.range.upperBound, max(control.range.lowerBound, number))
        value = (bounded / control.step).rounded() * control.step
    }
}

private struct DirectSlider: NSViewRepresentable {
    let model: ControlValue

    func makeNSView(context: Context) -> TrackSlider {
        let slider = TrackSlider(frame: .zero)
        slider.controlSize = .small
        slider.isVertical = false
        slider.trackFillColor = NSColor(ink)
        slider.setAccessibilityLabel(model.control.name)
        slider.setContentHuggingPriority(.defaultLow, for: .horizontal)
        slider.minValue = model.control.range.lowerBound
        slider.maxValue = model.control.range.upperBound
        slider.step = model.control.step
        slider.target = slider
        slider.action = #selector(TrackSlider.commitValue)
        return slider
    }

    func updateNSView(_ slider: TrackSlider, context: Context) {
        slider.onChange = model.set
        if slider.doubleValue != model.value { slider.doubleValue = model.value }
    }
}

final class TrackSlider: NSSlider {
    var step = 1.0
    var onChange: ((Double) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        positionThumb(event)
    }

    override func mouseDragged(with event: NSEvent) {
        positionThumb(event)
    }

    private func positionThumb(_ event: NSEvent) {
        let x = convert(event.locationInWindow, from: nil).x
        let inset = knobThickness / 2
        let fraction = (x - bounds.minX - inset) / max(1, bounds.width - 2 * inset)
        doubleValue = minValue + min(1, max(0, fraction)) * (maxValue - minValue)
        commitValue()
    }

    @objc func commitValue() {
        doubleValue = minValue + ((doubleValue - minValue) / step).rounded() * step
        onChange?(doubleValue)
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123, 125: doubleValue -= step
        case 124, 126: doubleValue += step
        default: super.keyDown(with: event); return
        }
        commitValue()
    }
}

private struct ConsoleButton: ButtonStyle {
    let selected: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom("Times New Roman", size: 14))
            .padding(.horizontal, 12)
            .frame(height: 34)
            .foregroundStyle(selected ? canvasColor : ink)
            .background(selected ? ink : panel, in: RoundedRectangle(cornerRadius: 0))
            .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(selected ? ink : lineColor))
            .opacity(!enabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

private struct VerticalDrag: NSViewRepresentable {
    let control: Control
    @Binding var value: Double

    func makeNSView(context: Context) -> DragView { DragView(frame: .zero) }

    func updateNSView(_ view: DragView, context: Context) {
        view.parameter = self
    }

    final class DragView: NSView {
        var parameter: VerticalDrag?
        private var originY: CGFloat = 0
        private var initialValue: Double = 0
        private var sensitivity: Double = 0

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard let parameter else { return }
            if event.clickCount == 2 { parameter.value = parameter.control.initial }
            originY = event.locationInWindow.y
            initialValue = parameter.value
            let range = parameter.control.range
            sensitivity = (range.upperBound - range.lowerBound) / (event.modifierFlags.contains(.shift) ? 1200 : 120)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let parameter else { return }
            let step = parameter.control.step
            let delta = event.locationInWindow.y - originY
            parameter.value = initialValue + (delta * sensitivity / step).rounded() * step
        }
    }
}

private struct Knob: View {
    let control: Control
    @Binding var value: Double
    @FocusState private var focused: Bool

    private var fraction: Double {
        (value - control.range.lowerBound) / (control.range.upperBound - control.range.lowerBound)
    }

    var body: some View {
        let angle: Double = 135 + 270 * fraction
        let radians: Double = angle * .pi / 180
        HStack(spacing: 10) {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = size.width / 2 - 4
                let stroke = StrokeStyle(lineWidth: 3, lineCap: .round)
                var track = Path()
                track.addArc(center: center, radius: radius, startAngle: .degrees(135),
                             endAngle: .degrees(405), clockwise: false)
                context.stroke(track, with: .color(lineColor), style: stroke)
                if fraction > 0 {
                    var fill = Path()
                    fill.addArc(center: center, radius: radius, startAngle: .degrees(135),
                                endAngle: .degrees(angle), clockwise: false)
                    context.stroke(fill, with: .color(ink), style: stroke)
                }
                context.fill(Path(ellipseIn: CGRect(x: center.x - 14, y: center.y - 14, width: 28, height: 28)),
                             with: .color(canvasColor))
                var marker = Path()
                marker.move(to: CGPoint(x: center.x + cos(radians) * 6, y: center.y + sin(radians) * 6))
                marker.addLine(to: CGPoint(x: center.x + cos(radians) * 11, y: center.y + sin(radians) * 11))
                context.stroke(marker, with: .color(ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .frame(width: 49, height: 49)
            .overlay(VerticalDrag(control: control, value: $value))
            VStack(alignment: .leading, spacing: 4) {
                Text(control.name).font(.custom("Times New Roman", size: 14))
                ValueEntry(control: control, value: $value, compact: false)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(canvasColor.opacity(0.58), in: RoundedRectangle(cornerRadius: 0))
        .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(focused ? ink : lineColor.opacity(0.65)))
        .contentShape(Rectangle())
        .focusable()
        .focused($focused)
        .onMoveCommand { direction in
            switch direction {
            case .up, .right: adjust(value + control.step)
            case .down, .left: adjust(value - control.step)
            default: break
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(control.name)
        .accessibilityValue(control.display(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: adjust(value + control.step)
            case .decrement: adjust(value - control.step)
            @unknown default: break
            }
        }
        .help("drag up or down. hold shift for fine adjustment. double-click to reset.")
    }

    private func adjust(_ candidate: Double) {
        value = (candidate / control.step).rounded() * control.step
    }
}

// Keep meter refreshes local to this layer, independent of control layout.
private struct LiveDisplay: NSViewRepresentable {
    @ObservedObject var audio: AudioController

    func makeNSView(context: Context) -> ScopeView {
        let view = ScopeView()
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: ScopeView, context: Context) {
        view.audio = audio
        view.refresh()
    }

    final class ScopeView: NSView {
        weak var audio: AudioController?
        private var timer: Timer?
        override var isFlipped: Bool { true }

        override func mouseDown(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard point.y >= 36, point.y <= 114, point.x >= 16, point.x <= bounds.width - 189 else { return }
            mouseDragged(with: event)
        }

        override func mouseDragged(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            audio?.scrub((point.x - 16) / max(1, bounds.width - 205))
            needsDisplay = true
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            refresh()
        }

        func refresh() {
            if window == nil || audio?.running != true {
                timer?.invalidate()
                timer = nil
            } else if timer == nil {
                let tick = Timer(timeInterval: 1.0 / 24, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.needsDisplay = true }
                }
                timer = tick
                RunLoop.main.add(tick, forMode: .common)
            }
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard let audio, bounds.width > 220 else { return }
            let data = audio.readDisplay()
            let width = bounds.width - 205
            let accent = NSColor(ink)
            let muted = NSColor(dim)
            func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ color: NSColor) {
                (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
                    .font: NSFont(name: "Times New Roman", size: 13) ?? NSFont.systemFont(ofSize: 13),
                    .foregroundColor: color
                ])
            }
            label("capture buffer", 16, 14, muted)
            label(audio.frozen ? "frozen" : audio.running ? "live" : "standby", width - 34, 14, accent)
            label("2 s view · auto scale", 16, 122, muted)
            if audio.running {
                label("\(data.voices) active grains  ·  \((audio.rate / 1000).formatted()) khz", width - 176, 122, muted)
            }
            NSColor(lineColor).setFill()
            for column in 0...16 {
                NSRect(x: 16 + width * CGFloat(column) / 16, y: 36, width: 0.5, height: 78).fill()
            }
            for row in 0...4 {
                NSRect(x: 16, y: 36 + CGFloat(row) * 19.5, width: width, height: 0.5).fill()
            }
            // The scope stores the signed peak for each time bin. Show both
            // sides of its amplitude envelope so a steady tone remains visible.
            let peak = data.wave.reduce(Float.zero) { max($0, abs($1)) }
            let scale = 37 / CGFloat(max(peak, 0.0001))
            let stride = width / CGFloat(max(1, data.wave.count))
            accent.setFill()
            NSRect(x: 16, y: 74.5, width: width, height: 1).fill()
            for (i, sample) in data.wave.enumerated() {
                let height = CGFloat(abs(sample)) * scale
                let x = 16 + stride * CGFloat(i)
                NSRect(x: x, y: 75 - height, width: max(1, stride - 1), height: 2 * height).fill()
            }
            if audio.running {
                let counts = (0..<4).map { ["a","b","c","d"][$0] + " " + String(audio.count($0)) }
                label(counts.joined(separator: "   "), 175, 122, accent)
                let delay = audio.layer.value("position").value
                if delay <= 2000 {
                    let x = 16 + width * (1 - delay / 2000)
                    NSRect(x: x, y: 31, width: 2, height: 88).fill()
                }
            }
            for (index, item) in [("in", data.input), ("l", data.left), ("r", data.right)].enumerated() {
                let y = CGFloat(40 + 28 * index)
                let db = 20 * log10(max(0.000001, item.1))
                label(item.0, width + 44, y, muted)
                label(db < -60 ? "−∞" : String(format: "%.0f", db), width + 160, y, muted)
                var rect = NSRect(x: width + 66, y: y + 5, width: 86, height: 5)
                NSColor(lineColor).setFill()
                rect.fill()
                rect.size.width *= CGFloat(min(1, max(0, (db + 60) / 60)))
                (db > -3 ? NSColor.white : accent).setFill()
                rect.fill()
            }
        }
    }
}
