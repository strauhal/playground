import AVFoundation
import CoreAudio
import GrainDSP
import SwiftUI

struct Control: Identifiable {
    let id: String
    let name: String
    let parameter: GrainParameter
    let range: ClosedRange<Double>
    let step: Double
    let initial: Double
    let unit: String

    func display(_ value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0)))
        return unit == "%" ? number + unit : [number, unit].filter { !$0.isEmpty }.joined(separator: " ")
    }

    static let grains: [Self] = [
        .init(id: "size", name: "size", parameter: GrainSize, range: 8...2000, step: 1, initial: 55, unit: "ms"),
        .init(id: "density", name: "density", parameter: GrainDensity, range: 1...2000, step: 1, initial: 48, unit: "hz"),
        .init(id: "position", name: "lookback", parameter: GrainPosition, range: 3...11999, step: 1, initial: 16, unit: "ms"),
        .init(id: "scatter", name: "scatter", parameter: GrainScatter, range: 0...3500, step: 1, initial: 8, unit: "ms"),
        .init(id: "pitch", name: "pitch", parameter: GrainPitch, range: -24...24, step: 0.1, initial: 0, unit: "st"),
        .init(id: "detune", name: "pitch jitter", parameter: GrainDetune, range: 0...12, step: 0.1, initial: 0.4, unit: "st"),
        .init(id: "spread", name: "stereo spread", parameter: GrainSpread, range: 0...100, step: 1, initial: 65, unit: "%"),
        .init(id: "reverse", name: "reverse chance", parameter: GrainReverse, range: 0...100, step: 1, initial: 0, unit: "%")
    ]
    static let signal: [Self] = [
        .init(id: "input", name: "input gain", parameter: GrainInput, range: -36...36, step: 0.1, initial: 12, unit: "db"),
        .init(id: "shape", name: "envelope fade", parameter: GrainShape, range: 2...50, step: 1, initial: 40, unit: "%"),
        .init(id: "feedback", name: "feedback", parameter: GrainFeedback, range: 0...95, step: 1, initial: 0, unit: "%"),
        .init(id: "mix", name: "wet mix", parameter: GrainMix, range: 0...100, step: 1, initial: 100, unit: "%"),
        .init(id: "output", name: "output gain", parameter: GrainOutput, range: -60...12, step: 0.1, initial: 0, unit: "db")
    ]
    static let voices: [Self] = [
        .init(id: "enabled", name: "on", parameter: GrainEnabled, range: 0...1, step: 1, initial: 0, unit: ""),
        .init(id: "level", name: "level", parameter: GrainLevel, range: -60...6, step: 0.1, initial: 0, unit: "db"),
        .init(id: "limit", name: "polyphony", parameter: GrainLimit, range: 1...256, step: 1, initial: 128, unit: ""),
        .init(id: "target", name: "target", parameter: GrainTarget, range: 0...1, step: 1, initial: 0, unit: ""),
    ]
    static let time: [Self] = [
        .init(id: "stretch", name: "stretch", parameter: GrainStretch, range: 1...64, step: 0.1, initial: 1, unit: "×"),
        .init(id: "diffusion", name: "diffusion", parameter: GrainDiffusion, range: 0...100, step: 1, initial: 0, unit: "%"),
        .init(id: "stutter", name: "stutter", parameter: GrainStutter, range: 0...1000, step: 1, initial: 0, unit: "ms"),
        .init(id: "decay", name: "freeze decay", parameter: GrainDecay, range: 0...120, step: 0.1, initial: 0, unit: "s"),
    ]
    static let harmony: [Self] = [
        .init(id: "chord", name: "chord", parameter: GrainChord, range: 0...4, step: 1, initial: 0, unit: ""),
        .init(id: "scale", name: "scale", parameter: GrainScale, range: 0...4, step: 1, initial: 0, unit: ""),
        .init(id: "glide", name: "glide", parameter: GrainGlide, range: -24...24, step: 0.1, initial: 0, unit: "st"),
        .init(id: "pitchreturn", name: "return pitch", parameter: GrainPitchReturn, range: -24...24, step: 0.1, initial: 0, unit: "st"),
    ]
    static let texture: [Self] = [
        .init(id: "drive", name: "distortion", parameter: GrainDrive, range: 0...100, step: 1, initial: 0, unit: "%"),
        .init(id: "crush", name: "bit crush", parameter: GrainCrush, range: 0...100, step: 1, initial: 0, unit: "%"),
        .init(id: "erosion", name: "erosion", parameter: GrainErosion, range: 0...100, step: 1, initial: 0, unit: "%"),
        .init(id: "drop", name: "dropout", parameter: GrainDrop, range: 0...100, step: 1, initial: 0, unit: "%"),
        .init(id: "spectral", name: "spectral freeze", parameter: GrainSpectral, range: 0...1, step: 1, initial: 0, unit: ""),
    ]
    static let space: [Self] = [
        .init(id: "orbit", name: "orbit", parameter: GrainOrbit, range: 0...10, step: 0.1, initial: 0, unit: "hz"),
        .init(id: "doppler", name: "doppler", parameter: GrainDoppler, range: 0...12, step: 0.1, initial: 0, unit: "st"),
        .init(id: "channel", name: "channel", parameter: GrainChannel, range: 0...2, step: 1, initial: 0, unit: ""),
    ]
    static let returns: [Self] = [
        .init(id: "senda", name: "from a", parameter: GrainSendA, range: 0...95, step: 1, initial: 0, unit: "%"),
        .init(id: "sendb", name: "from b", parameter: GrainSendB, range: 0...95, step: 1, initial: 0, unit: "%"),
        .init(id: "sendc", name: "from c", parameter: GrainSendC, range: 0...95, step: 1, initial: 0, unit: "%"),
        .init(id: "sendd", name: "from d", parameter: GrainSendD, range: 0...95, step: 1, initial: 0, unit: "%"),
    ]
    static let master = signal.filter { ["input","output","mix"].contains($0.id) }
    static let local = signal.filter { ["shape","feedback"].contains($0.id) }
    static let engine = grains + local + voices + time + harmony + texture + space + returns
    static let destinations = (engine + master).filter { $0.range.upperBound > 4 }
    var global: Bool { Self.master.contains { $0.id == id } }
}

@MainActor
final class ControlValue: ObservableObject {
    let control: Control
    @Published private(set) var value: Double
    var onChange: ((Double) -> Void)?

    init(_ control: Control) {
        self.control = control
        value = control.initial
    }

    func set(_ candidate: Double) {
        let bounded = min(control.range.upperBound, max(control.range.lowerBound, candidate))
        guard bounded != value else { return }
        value = bounded
        onChange?(bounded)
    }
}

private final class Processor {
    let pointer: OpaquePointer

    init?(sampleRate: Double) {
        guard let pointer = grain_create(sampleRate) else { return nil }
        self.pointer = pointer
    }
    deinit { grain_destroy(pointer) }

    func set(_ control: Control, _ value: Double, engine: Int) {
        grain_engine_set(pointer, UInt32(engine), control.parameter, Float(control.unit == "%" ? value / 100 : value))
    }
}

private struct AudioSetupError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

// The setup queue owns graph and capture mutations. UI access goes through atomic DSP controls.
private final class AudioSession: @unchecked Sendable {
    let graph: AVAudioEngine
    let processor: Processor
    let rate: Double
    private var capture: OpaquePointer?

    init(input: AudioDeviceID, output: AudioDeviceID,
         settings: [(Int, Control, Double)], muted: Bool) throws {
        let graph = AVAudioEngine()
        let outputNode = graph.outputNode
        guard let unit = outputNode.audioUnit else { throw AudioSetupError("No output audio unit available.") }
        var device = output
        let routeStatus = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice,
                                               kAudioUnitScope_Global, 0, &device,
                                               UInt32(MemoryLayout.size(ofValue: device)))
        guard routeStatus == noErr else { throw AudioSetupError("Couldn’t select the audio output (\(routeStatus)).") }

        let format = outputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let stereo = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2),
              let processor = Processor(sampleRate: format.sampleRate) else {
            throw AudioSetupError("The selected output format is unavailable.")
        }
        for (index, control, value) in settings { processor.set(control, value, engine: index) }
        grain_set(processor.pointer, GrainMute, muted ? 1 : 0)

        var status: OSStatus = noErr
        guard let capture = grain_capture_open(processor.pointer, input, &status) else {
            throw AudioSetupError("Couldn’t open the selected audio input (\(status)).")
        }
        let source = AVAudioSourceNode(format: stereo) { silence, _, frames, output in
            grain_render(processor.pointer, output, frames)
            silence.pointee = false
            return noErr
        }
        graph.attach(source)
        graph.connect(source, to: graph.mainMixerNode, format: stereo)
        do {
            status = grain_capture_start(capture)
            guard status == noErr else { throw AudioSetupError("Couldn’t start the selected audio input (\(status)).") }
            try graph.start()
        } catch {
            grain_capture_close(capture)
            throw error
        }
        self.capture = capture
        self.graph = graph
        self.processor = processor
        rate = format.sampleRate
    }

    deinit { stop() }

    func stop() {
        guard let capture else { return }
        self.capture = nil
        graph.stop()
        grain_capture_close(capture)
    }
}

@MainActor
final class AudioController: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var busy = false
    @Published private(set) var message: String?
    @Published private(set) var rate = 0.0
    @Published private(set) var devices = AudioDevices()
    @Published private(set) var inputID: AudioDeviceID = 0
    @Published private(set) var outputID: AudioDeviceID = 0
    @Published var frozen = false { didSet { setFlag(GrainFreeze, frozen) } }
    @Published var muted = false { didSet { setFlag(GrainMute, muted) } }

    @Published var selected = 0
    @Published var patch = "initial"
    let layers = (0..<4).map { Layer(index: $0) }
    let master = Control.master.map(ControlValue.init)
    var layer: Layer { layers[selected] }
    var signalControls: [ControlValue] { [master[0]] + layer.controls(Control.local) + Array(master.dropFirst()) }
    private var settings: [(Int, Control, Double)] {
        master.map { (0, $0.control, $0.value) } + layers.flatMap { layer in
            layer.values.map { (layer.index, $0.control, $0.value) }
        }
    }
    let midi = MidiInput()
    private var modulationTimer: Timer?
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var overridden = Set<String>()
    private var choirStart: TimeInterval?
    private let queue = DispatchQueue(label: "LiveGranulator.AudioSetup", qos: .userInitiated)
    private var session: AudioSession?
    private var observer: NSObjectProtocol?
    private var deviceObservers: [(AudioObjectPropertySelector, AudioObjectPropertyListenerBlock)] = []

    init() {
        for layer in layers {
            let index = layer.index
            for value in layer.values + (index == 0 ? master : []) {
                let control = value.control
                value.onChange = { [weak self] value in self?.session?.processor.set(control, value, engine: index) }
            }
        }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.modulate() }
        }
        modulationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        for selector in AudioDevices.selectors {
            var property = AudioDevices.address(selector)
            let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                let devices = AudioDevices.scan()
                Task { @MainActor in self?.refreshDevices(devices) }
            }
            if AudioObjectAddPropertyListenerBlock(AudioDevices.system, &property, queue, listener) == noErr {
                deviceObservers.append((selector, listener))
            }
        }
        queue.async { [weak self] in
            let devices = AudioDevices.scan()
            Task { @MainActor in self?.refreshDevices(devices) }
        }
    }

    deinit {
        modulationTimer?.invalidate()
        for (selector, listener) in deviceObservers {
            var property = AudioDevices.address(selector)
            AudioObjectRemovePropertyListenerBlock(AudioDevices.system, &property, queue, listener)
        }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        session?.stop()
    }

    func reset() {
        for value in master { value.set(value.control.initial) }
        load("initial")
        frozen = false
    }

    func selectInput(_ id: AudioDeviceID) {
        guard id != inputID else { return }
        inputID = id
        if running { reconfigure(start: true) }
    }

    func selectOutput(_ id: AudioDeviceID) {
        guard id != outputID else { return }
        outputID = id
        if running { reconfigure(start: true) }
    }

    private func refreshDevices(_ update: AudioDevices) {
        guard devices != update else { return }
        let previous = route
        let inputGone = inputID != 0 && !update.inputs.contains { $0.id == inputID }
        let outputGone = outputID != 0 && !update.outputs.contains { $0.id == outputID }
        devices = update
        if inputGone || outputGone {
            if inputGone { inputID = 0 }
            if outputGone { outputID = 0 }
            if running { reconfigure(start: false) }
            message = "The selected device disconnected. Choose an available device and start audio."
        } else if running && (route.input != previous.input || route.output != previous.output) {
            reconfigure(start: true)
        }
    }

    private var route: (input: AudioDeviceID, output: AudioDeviceID) {
        (inputID == 0 ? devices.defaultInput : inputID, outputID == 0 ? devices.defaultOutput : outputID)
    }

    private func setFlag(_ parameter: GrainParameter, _ enabled: Bool) {
        guard let processor = session?.processor else { return }
        grain_set(processor.pointer, parameter, enabled ? 1 : 0)
    }

    func toggle() {
        guard !busy else { return }
        message = nil
        if running {
            reconfigure(start: false)
        } else {
            busy = true
            Task {
                guard await AVCaptureDevice.requestAccess(for: .audio) else {
                    busy = false
                    message = "Allow microphone access in System Settings → Privacy & Security → Microphone."
                    return
                }
                reconfigure(start: true)
            }
        }
    }

    private func reconfigure(start: Bool) {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        choirStart = nil
        let oldSession = session
        session = nil
        running = false
        frozen = false
        rate = 0
        busy = true
        let requested = route
        let settings = self.settings
        let muted = self.muted

        queue.async { [weak self] in
            oldSession?.stop()
            let result = Result<AudioSession?, Error> {
                guard start else { return nil }
                guard requested.input != 0, requested.output != 0 else {
                    throw AudioSetupError("Choose an available input and output.")
                }
                return try AudioSession(input: requested.input, output: requested.output, settings: settings, muted: muted)
            }
            Task { @MainActor in self?.finish(result, requested: requested) }
        }
    }

    private func finish(_ result: Result<AudioSession?, Error>, requested: (input: AudioDeviceID, output: AudioDeviceID)) {
        busy = false
        switch result {
        case .success(let session?):
            self.session = session
            if route.input != requested.input || route.output != requested.output {
                reconfigure(start: true)
                return
            }
            for (index, control, value) in settings { session.processor.set(control, value, engine: index) }
            setFlag(GrainMute, muted)
            rate = session.rate
            running = true
            observer = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: session.graph, queue: .main
            ) { [weak self, weak session] _ in
                Task { @MainActor in
                    guard let self, let session, self.session === session else { return }
                    self.reconfigure(start: false)
                    self.message = "Audio configuration changed. Start audio to reconnect."
                }
            }
        case .success(nil):
            break
        case .failure(let error):
            message = error.localizedDescription
        }
    }

    func modulate() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = min(now - lastTick, 0.1)
        lastTick = now
        guard let processor = session?.processor else { return }
        if patch == "infinite choir", !frozen {
            var peak: Float = 0, l: Float = 0, r: Float = 0
            var count: UInt32 = 0
            grain_meter(processor.pointer, &peak, &l, &r, &count)
            if choirStart == nil && peak > 0.0001 { choirStart = now }
            if let start = choirStart, now - start > 1.2 {
                frozen = true
                choirStart = .infinity
            }
        } else {
            choirStart = frozen ? .infinity : nil
        }
        let enabled = layers.filter { $0.enabled && !$0.routes.isEmpty }
        if enabled.isEmpty && overridden.isEmpty { return }
        var input: Float = 0, left: Float = 0, right: Float = 0
        var voices: UInt32 = 0
        grain_meter(processor.pointer, &input, &left, &right, &voices)
        let frequency = Double(grain_frequency(processor.pointer))
        var offsets: [String: Double] = [:]
        for layer in enabled {
            for route in layer.routes {
                let control = route.destination
                let source = route.advance(delta, amplitude: Double(input), frequency: frequency,
                                           point: layer.point, midi: midi)
                let key = control.global ? control.id : "\(layer.index)\(control.id)"
                offsets[key, default: 0] += source * route.depth / 100 * (control.range.upperBound - control.range.lowerBound)
            }
        }
        for (index, control, value) in settings {
            let key = control.global ? control.id : "\(index)\(control.id)"
            guard offsets[key] != nil || overridden.contains(key) else { continue }
            let modulated = min(control.range.upperBound, max(control.range.lowerBound, value + (offsets[key] ?? 0)))
            processor.set(control, control.step == 1 ? modulated.rounded() : modulated, engine: index)
        }
        overridden = Set(offsets.keys)
    }

    func scrub(_ fraction: Double) {
        layer.set("position", (max(0, min(1, 1-fraction)) * 2000).rounded())
    }

    func count(_ index: Int) -> UInt32 {
        guard let processor = session?.processor else { return 0 }
        return grain_count(processor.pointer, UInt32(index))
    }

    func readDisplay() -> (input: Float, left: Float, right: Float, voices: UInt32, wave: [Float]) {
        guard let processor = session?.processor else { return (0, 0, 0, 0, []) }
        var input: Float = 0, left: Float = 0, right: Float = 0
        var voices: UInt32 = 0
        grain_meter(processor.pointer, &input, &left, &right, &voices)
        var wave = Array(repeating: Float(0), count: Int(GrainScopeCount))
        wave.withUnsafeMutableBufferPointer { grain_scope(processor.pointer, $0.baseAddress!) }
        return (input, left, right, voices, wave)
    }
}
