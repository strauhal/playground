import SwiftUI
import CoreMIDI

@MainActor
final class Layer: ObservableObject, Identifiable {
    let index: Int
    let values = Control.engine.map(ControlValue.init)
    @Published var routes: [Route] = []
    @Published var point = CGPoint(x: 0.5, y: 0.5)
    var enabled: Bool { value("enabled").value > 0 }

    init(index: Int) {
        self.index = index
        reset()
    }

    func value(_ id: String) -> ControlValue {
        guard let value = values.first(where: { $0.control.id == id }) else {
            preconditionFailure("unknown parameter \(id)")
        }
        return value
    }

    func controls(_ list: [Control]) -> [ControlValue] {
        list.map { value($0.id) }
    }

    func set(_ id: String, _ amount: Double) { value(id).set(amount) }

    func reset() {
        routes = []
        point = CGPoint(x: 0.5, y: 0.5)
        for item in values { item.set(item.control.initial) }
        if index == 0 { set("enabled", 1) }
    }
}

enum Source: String, CaseIterable {
    case sine, triangle, square, random
    case walk = "random walk"
    case hold = "sample and hold"
    case amplitude, frequency, envelope
    case x = "pad x", y = "pad y", midi = "midi cc"
}

@MainActor
final class Route: ObservableObject, Identifiable {
    @Published var source: Source
    @Published var destinationID: String
    @Published var depth: Double
    @Published var rate: Double
    @Published var cc = 1
    private var phase = 0.0
    private var start = 0.0
    private var end = Double.random(in: -1...1)
    private var follower = 0.0
    var destination: Control { Control.destinations.first { $0.id == destinationID } ?? Control.grains[0] }

    init(_ source: Source = .sine, _ destination: String = "pitch", _ depth: Double = 5, _ rate: Double = 0.3) {
        self.source = source
        destinationID = destination
        self.depth = depth
        self.rate = rate
    }

    func advance(_ delta: Double, amplitude: Double, frequency: Double, point: CGPoint, midi: MidiInput) -> Double {
        phase += delta * rate
        if phase >= 1 {
            phase.formTruncatingRemainder(dividingBy: 1)
            start = end
            end = source == .walk ? min(1, max(-1, start + Double.random(in: -0.5...0.5))) : Double.random(in: -1...1)
        }
        switch source {
        case .sine: return sin(phase * 2 * .pi)
        case .triangle: return 1 - 4 * abs(phase - 0.5)
        case .square: return phase < 0.5 ? 1 : -1
        case .random: return start + (end - start) * phase
        case .walk: return start + (end - start) * phase * phase * (3 - 2 * phase)
        case .hold: return end
        case .amplitude: return min(1, amplitude)
        case .frequency: return min(1, frequency / 2000)
        case .envelope:
            let speed = amplitude > follower ? 30 : rate
            follower += (min(1, amplitude) - follower) * (1 - exp(-delta * speed))
            return follower
        case .x: return point.x * 2 - 1
        case .y: return point.y * 2 - 1
        case .midi: return midi.values[min(127, max(0, cc))]
        }
    }
}

@MainActor
final class MidiInput {
    private var client = MIDIClientRef()
    private var port = MIDIPortRef()
    private var connected = Set<MIDIEndpointRef>()
    private(set) var values = Array(repeating: 0.0, count: 128)

    init() {
        guard MIDIClientCreateWithBlock("live granulator" as CFString, &client, { [weak self] _ in
            Task { @MainActor in self?.connect() }
        }) == noErr else { return }
        guard MIDIInputPortCreateWithProtocol(client, "controls" as CFString, ._1_0, &port, { [weak self] events, _ in
            withUnsafePointer(to: events.pointee.packet) { first in
                var packet = first
                for _ in 0..<events.pointee.numPackets {
                    let count = Int(packet.pointee.wordCount)
                    withUnsafePointer(to: packet.pointee.words) { words in
                        let data = UnsafeRawPointer(words).assumingMemoryBound(to: UInt32.self)
                        for i in 0..<count {
                            let word = data[i]
                            guard word >> 28 == 2, (word >> 20) & 15 == 11 else { continue }
                            let index = Int((word >> 8) & 127)
                            let value = Double(word & 127) / 127
                            Task { @MainActor in self?.values[index] = value }
                        }
                    }
                    packet = UnsafePointer(MIDIEventPacketNext(packet))
                }
            }
        }) == noErr else { return }
        connect()
    }

    private func connect() {
        guard port != 0 else { return }
        let sources = Set((0..<MIDIGetNumberOfSources()).map { MIDIGetSource($0) })
        connected.formIntersection(sources)
        for source in sources.subtracting(connected) where MIDIPortConnectSource(port, source, nil) == noErr {
            connected.insert(source)
        }
    }

    deinit {
        if client != 0 { MIDIClientDispose(client) }
    }
}

extension AudioController {
    static let originals = ["initial", "dust", "cathedral", "broken tape", "infinite choir",
                          "memory decay", "black hole", "swarm", "ghost radio", "four corners"]
    static let patches = originals + performances.map(\.name) + lush.map(\.name)

    func load(_ name: String) {
        if patch == "infinite choir" && name != patch { frozen = false }
        for layer in layers { layer.reset() }
        selected = 0
        patch = name
        func setup(_ index: Int, _ settings: [String: Double], _ routes: [Route] = []) {
            let engine = layers[index]
            for (key, amount) in settings { engine.set(key, amount) }
            engine.routes = routes
            engine.set("enabled", 1)
        }
        switch name {
        case "dust":
            setup(0, ["size": 24, "target": 1, "limit": 144, "density": 1750, "scatter": 650, "position": 700, "spread": 100, "detune": 9, "level": -6])
        case "cathedral":
            setup(0, ["size": 1800, "density": 30, "position": 900, "scatter": 700, "chord": 2, "feedback": 52, "level": -8])
            setup(1, ["size": 1200, "pitch": -12, "senda": 40, "orbit": 0.1, "level": -12])
        case "broken tape":
            setup(0, ["stutter": 190, "drop": 28, "reverse": 23, "crush": 45, "glide": -2], [Route(.walk, "pitch", 8, 3)])
        case "infinite choir":
            setup(0, ["chord": 3, "size": 700, "detune": 0.2, "scatter": 220, "level": -6])
            setup(1, ["pitch": -12, "size": 900, "spread": 100, "level": -10])
            if running { frozen = true }
        case "memory decay":
            setup(0, ["size": 360, "feedback": 84, "erosion": 85, "crush": 35, "decay": 45, "position": 310], [Route(.triangle, "crush", 25, 0.04)])
        case "black hole":
            setup(0, ["size": 550, "density": 220, "feedback": 70, "pitchreturn": -5, "glide": -12, "orbit": 0.5, "level": -8], [Route(.sine, "density", 10, 0.065)])
        case "swarm":
            setup(0, ["size": 450, "limit": 180, "target": 1, "orbit": 0.4, "detune": 0.7, "doppler": 0.6, "scatter": 200, "position": 300, "level": -10])
        case "ghost radio":
            setup(0, ["diffusion": 100, "size": 240, "density": 8, "drop": 31, "reverse": 45, "drive": 25])
        case "four corners":
            setup(0, ["channel": 1, "size": 1000, "stretch": 8, "level": -9])
            setup(1, ["channel": 2, "size": 18, "density": 75, "level": -8])
            setup(2, ["reverse": 100, "position": 800, "scatter": 600, "level": -12])
            setup(3, ["chord": 4, "size": 550, "orbit": 0.2, "level": -12])
        default:
            guard let performance = (Self.performances + Self.lush).first(where: { $0.name == name }) else { return }
            for (index, voice) in performance.layers.enumerated() {
                setup(index, voice.settings, voice.routes())
            }
        }
    }
}
