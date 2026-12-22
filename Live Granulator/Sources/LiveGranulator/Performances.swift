import Foundation

struct Performance {
    struct Voice {
        let settings: [String: Double]
        let routes: @MainActor () -> [Route]

        init(_ settings: [String: Double], routes: @escaping @MainActor () -> [Route]) {
            self.settings = settings
            self.routes = routes
        }
    }

    let name: String
    let layers: [Voice]

    init(_ name: String, _ layers: Voice...) {
        self.name = name
        self.layers = layers
    }
}

extension AudioController {
    static let performances: [Performance] = [
        Performance("glass rain",
            .init(["size":38, "density":155, "position":460, "scatter":420, "pitch":12, "detune":9,
                   "scale":4, "diffusion":8, "drive":11, "drop":23, "orbit":0.4, "sendb":18, "level":-10]) {
                [Route(.hold,"pitch",12,3), Route(.triangle,"scatter",6,0.2)]
            },
            .init(["size":640, "density":15, "stretch":4, "chord":2, "senda":39, "pitchreturn":7,
                   "reverse":80, "crush":18, "spread":100, "level":-13]) { [Route(.walk,"position",8,0.4)] }),
        Performance("submerged",
            .init(["size":930, "density":19, "stretch":7, "pitch":-12, "glide":-2, "scatter":540,
                   "position":620, "erosion":44, "orbit":0.1, "doppler":2, "sendb":34, "level":-8]) {
                [Route(.sine,"glide",5,0.09), Route(.envelope,"drive",30,1)]
            },
            .init(["size":370, "pitch":-5, "reverse":100, "diffusion":36, "chord":2, "drop":33,
                   "senda":27, "orbit":0.3, "level":-15]) { [Route(.random,"spread",27,0.8)] }),
        Performance("needle skip",
            .init(["size":22, "density":73, "stutter":125, "scale":1, "pitch":7, "crush":55,
                   "spread":94, "orbit":2, "sendb":37, "shape":14, "level":-10]) {
                [Route(.square,"drop",85,2), Route(.hold,"position",8,4)]
            },
            .init(["size":77, "density":22, "stutter":250, "pitch":-12, "drive":36, "senda":22,
                   "reverse":50, "doppler":2, "orbit":1, "level":-12]) { [Route(.triangle,"glide",9,1)] }),
        Performance("twin reels",
            .init(["channel":1, "size":170, "stretch":1.5, "pitch":-0.3, "glide":1, "sendb":44,
                   "drive":16, "position":125, "level":-6]) { [Route(.walk,"pitch",2,0.7)] },
            .init(["channel":2, "size":270, "stretch":1.8, "pitch":0.3, "glide":-1, "senda":44,
                   "crush":21, "position":260, "level":-6]) { [Route(.sine,"pitch",1,0.33)] }),
        Performance("solar flare",
            .init(["size":210, "density":124, "diffusion":12, "chord":3, "glide":12, "drive":46,
                   "orbit":1.1, "doppler":4, "sendb":28, "pitchreturn":7, "level":-13]) {
                [Route(.envelope,"glide",22,2), Route(.triangle,"reverse",70,0.2)]
            },
            .init(["size":780, "stretch":8, "scale":2, "detune":12, "senda":45, "drop":30,
                   "pitch":12, "spread":99, "level":-15]) { [Route(.walk,"orbit",8,0.22)] }),
        Performance("salt flats",
            .init(["size":14, "target":1, "limit":64, "diffusion":63, "scale":3, "detune":12,
                   "erosion":65, "crush":49, "orbit":0.6, "senda":41, "level":-9]) {
                [Route(.random,"size",2,2), Route(.amplitude,"crush",30), Route(.walk,"doppler",21,0.25)]
            }),
        Performance("frozen brass",
            .init(["size":440, "stretch":5, "chord":2, "spectral":1, "drive":21, "scatter":68,
                   "spread":88, "orbit":0.2, "sendb":25, "level":-9]) { [Route(.sine,"level",4,0.18)] },
            .init(["size":96, "pitch":-12, "glide":3, "stutter":440, "drive":51, "senda":52,
                   "orbit":0.3, "doppler":1, "level":-14]) { [Route(.envelope,"pitch",8,0.8)] }),
        Performance("mirror maze",
            .init(["size":340, "reverse":100, "stretch":2, "chord":4, "drop":18, "orbit":0.5,
                   "sendc":42, "pitchreturn":-7, "level":-10]) { [Route(.triangle,"position",16,0.1)] },
            .init(["size":110, "stutter":333, "pitch":7, "crush":37, "senda":46, "spread":97,
                   "level":-12]) { [Route(.hold,"reverse",95,3)] },
            .init(["size":850, "diffusion":47, "pitch":-5, "erosion":52, "orbit":0.2, "sendb":48,
                   "level":-14]) { [Route(.sine,"detune",13,0.11)] }),
        Performance("flutter choir",
            .init(["size":1050, "density":31, "stretch":9, "chord":4, "detune":0.2, "drive":9,
                   "orbit":0.2, "sendb":31, "level":-10]) { [Route(.sine,"pitch",0.8,4), Route(.walk,"position",6,0.4)] },
            .init(["size":670, "stretch":3, "chord":1, "pitch":7, "drop":23, "senda":34,
                   "orbit":0.5, "level":-13]) { [Route(.sine,"glide",3,2.1)] }),
        Performance("flyby",
            .init(["size":75, "density":94, "stutter":560, "pitch":-7, "glide":-6, "drive":23,
                   "orbit":1.4, "doppler":9, "spread":5, "sendb":35, "level":-10]) {
                [Route(.triangle,"orbit",9,0.23), Route(.frequency,"pitch",18)]
            },
            .init(["size":54, "diffusion":17, "chord":2, "crush":39, "drop":38, "orbit":0.7,
                   "senda":48, "level":-14]) { [Route(.random,"glide",21,1)] }),
        Performance("afterimage",
            .init(["size":1600, "density":11, "diffusion":26, "decay":28, "scale":4, "detune":9,
                   "erosion":77, "orbit":0.1, "sendb":54, "level":-9]) {
                [Route(.sine,"scatter",9,0.04), Route(.walk,"drive",21,0.35)]
            },
            .init(["size":280, "stretch":12, "pitch":-12, "reverse":74, "drive":13, "senda":30,
                   "pitchreturn":-5, "spread":98, "level":-15]) { [Route(.envelope,"drop",95,0.5)] }),
        Performance("four winds",
            .init(["size":550, "density":40, "stretch":6, "chord":2, "drive":14, "orbit":0.3,
                   "sendd":32, "level":-12]) { [Route(.sine,"position",12,0.08)] },
            .init(["size":42, "stutter":165, "pitch":12, "scale":4, "crush":30, "channel":1,
                   "senda":39, "level":-15]) { [Route(.hold,"pitch",17,2)] },
            .init(["size":190, "reverse":85, "diffusion":53, "glide":-7, "drop":16, "channel":2,
                   "sendb":37, "level":-14]) { [Route(.triangle,"size",6,0.24)] },
            .init(["size":1250, "stretch":16, "pitch":-12, "erosion":40, "orbit":0.1, "sendc":42,
                   "level":-13]) { [Route(.walk,"glide",6,0.18)] })
    ]
}
