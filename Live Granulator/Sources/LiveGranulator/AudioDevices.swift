import CoreAudio
import Foundation

struct AudioDevice: Identifiable, Equatable {
    let id: AudioDeviceID
    let name: String
}

struct AudioDevices: Equatable {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static let selectors = [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultInputDevice,
                            kAudioHardwarePropertyDefaultOutputDevice]

    var inputs: [AudioDevice] = []
    var outputs: [AudioDevice] = []
    var defaultInput: AudioDeviceID = 0
    var defaultOutput: AudioDeviceID = 0

    static func address(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func scan() -> Self {
        var result = Self()
        result.defaultInput = defaultDevice(kAudioHardwarePropertyDefaultInputDevice)
        result.defaultOutput = defaultDevice(kAudioHardwarePropertyDefaultOutputDevice)
        var property = address(kAudioHardwarePropertyDevices)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &bytes) == noErr, bytes > 0 else {
            return result
        }
        var ids = Array(repeating: AudioDeviceID(0), count: Int(bytes) / MemoryLayout<AudioDeviceID>.size)
        let status = ids.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(system, &property, 0, nil, &bytes, $0.baseAddress!)
        }
        guard status == noErr else { return result }
        for id in ids.prefix(Int(bytes) / MemoryLayout<AudioDeviceID>.size) {
            guard let name = name(of: id) else { continue }
            let device = AudioDevice(id: id, name: name)
            if hasChannels(id, scope: kAudioDevicePropertyScopeInput) { result.inputs.append(device) }
            if hasChannels(id, scope: kAudioDevicePropertyScopeOutput) { result.outputs.append(device) }
        }
        result.inputs.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        result.outputs.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return result
    }

    private static func defaultDevice(_ selector: AudioObjectPropertySelector) -> AudioDeviceID {
        var property = address(selector)
        var device: AudioDeviceID = 0
        var size = UInt32(MemoryLayout.size(ofValue: device))
        return AudioObjectGetPropertyData(system, &property, 0, nil, &size, &device) == noErr ? device : 0
    }

    private static func name(of device: AudioDeviceID) -> String? {
        var property = address(kAudioObjectPropertyName)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: name))
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, &name) == noErr else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private static func hasChannels(_ device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var property = address(kAudioDevicePropertyStreamConfiguration, scope: scope)
        var bytes: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &property, 0, nil, &bytes) == noErr,
              bytes >= MemoryLayout<AudioBufferList>.size else { return false }
        let storage = UnsafeMutableRawPointer.allocate(byteCount: Int(bytes), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { storage.deallocate() }
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &bytes, storage) == noErr else { return false }
        let list = UnsafeMutableAudioBufferListPointer(storage.assumingMemoryBound(to: AudioBufferList.self))
        return list.contains { $0.mNumberChannels > 0 }
    }
}
