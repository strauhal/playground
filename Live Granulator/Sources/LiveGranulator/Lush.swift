import Foundation

extension AudioController {
    // Keep a stable pitch reference in the foreground. Delayed layers carry
    // the wider intervals, longer fades and independent modulation cycles.
    static let lush: [Performance] = [
        Performance("soft focus",
            .init(["size": 92, "density": 38, "position": 9, "scatter": 0, "detune": 0,
                   "shape": 50, "spread": 10, "level": -2]) { [] },
            .init(["size": 320, "density": 38, "position": 56, "scatter": 31, "detune": 0.1,
                   "pitch": -0.1, "shape": 48, "spread": 92, "level": -10]) {
                [Route(.sine, "pitch", 0.09, 0.17)]
            },
            .init(["size": 490, "density": 26, "position": 113, "scatter": 62, "detune": 0.1,
                   "pitch": 0.1, "shape": 50, "spread": 100, "senda": 18, "level": -12]) {
                [Route(.sine, "pitch", 0.12, 0.11)]
            }),

        Performance("rosewater",
            .init(["size": 260, "density": 36, "position": 34, "scatter": 16, "detune": 0.1,
                   "shape": 49, "spread": 50, "level": -4]) { [Route(.sine, "spread", 13, 0.07)] },
            .init(["size": 1120, "density": 26, "position": 790, "scatter": 490, "reverse": 100,
                   "detune": 0.1, "shape": 50, "spread": 100, "level": -8]) {
                [Route(.sine, "level", 3, 0.09)]
            },
            .init(["size": 460, "density": 19, "position": 1550, "scatter": 610, "pitch": 12,
                   "shape": 46, "detune": 0.1, "sendb": 29, "spread": 96, "level": -17]) {
                [Route(.walk, "scatter", 4, 0.18)]
            }),

        Performance("string garden",
            .init(["size": 470, "density": 52, "position": 112, "scatter": 95, "shape": 50,
                   "detune": 0.1, "spread": 75, "level": -5]) { [Route(.sine, "pitch", 0.08, 4.7)] },
            .init(["size": 920, "density": 37, "position": 310, "scatter": 240, "shape": 49,
                   "detune": 0.2, "pitch": 0.1, "spread": 100, "level": -8]) {
                [Route(.sine, "pitch", 0.1, 5.2), Route(.triangle, "level", 2, 0.13)]
            },
            .init(["size": 1330, "density": 23, "position": 430, "scatter": 320, "pitch": -12,
                   "detune": 0.1, "spread": 24, "shape": 50, "level": -12]) {
                [Route(.envelope, "level", -6, 1.2)]
            },
            .init(["size": 760, "density": 20, "position": 1270, "scatter": 390, "pitch": 12,
                   "detune": 0.1, "spread": 96, "shape": 50, "level": -19]) {
                [Route(.sine, "level", 4, 0.06)]
            }),

        Performance("pearl diver",
            .init(["size": 110, "density": 34, "position": 12, "scatter": 0, "detune": 0,
                   "shape": 50, "spread": 16, "level": -3]) { [] },
            .init(["size": 190, "density": 29, "position": 375, "scatter": 14, "pitch": 12,
                   "detune": 0.1, "spread": 94, "shape": 46, "level": -10]) {
                [Route(.triangle, "spread", 6, 0.12)]
            },
            .init(["size": 350, "density": 31, "position": 750, "scatter": 39, "pitch": 7,
                   "detune": 0.1, "spread": 78, "sendb": 48, "shape": 50, "level": -13]) {
                [Route(.sine, "level", 2, 0.08)]
            },
            .init(["size": 820, "density": 16, "position": 1500, "scatter": 210, "pitch": -12,
                   "spread": 35, "sendc": 36, "shape": 49, "level": -16]) { [] }),

        Performance("low lanterns",
            .init(["size": 680, "density": 36, "position": 130, "scatter": 87, "pitch": -12,
                   "shape": 50, "spread": 18, "detune": 0.1, "level": -5.5]) {
                [Route(.sine, "level", 1.5, 0.07)]
            },
            .init(["size": 1350, "density": 17, "position": 730, "scatter": 450, "pitch": -5,
                   "shape": 50, "detune": 0.1, "spread": 83, "level": -12.5]) {
                [Route(.walk, "pitch", 0.15, 0.24)]
            },
            .init(["size": 420, "density": 22, "position": 55, "scatter": 39, "detune": 0.1,
                   "shape": 45, "spread": 80, "level": -10.5]) { [Route(.sine, "spread", 16, 0.1)] }),

        Performance("sun through glass",
            .init(["size": 340, "density": 31, "position": 48, "scatter": 38, "detune": 0.1,
                   "spread": 44, "shape": 49, "level": -5]) { [] },
            .init(["size": 750, "density": 22, "position": 620, "scatter": 270, "pitch": 4,
                   "shape": 50, "detune": 0.1, "spread": 89, "level": -12]) {
                [Route(.sine, "level", 3, 0.1)]
            },
            .init(["size": 1100, "density": 17, "position": 1340, "scatter": 550, "pitch": 7,
                   "shape": 50, "detune": 0.1, "spread": 98, "level": -11]) {
                [Route(.sine, "level", 3, 0.067)]
            },
            .init(["size": 630, "density": 21, "position": 2300, "scatter": 740, "pitch": 14,
                   "shape": 50, "detune": 0.1, "spread": 100, "level": -18]) {
                [Route(.envelope, "level", -10, 0.9)]
            }),

        Performance("blue hour",
            .init(["size": 440, "density": 29, "position": 93, "scatter": 72, "shape": 48,
                   "detune": 0.1, "spread": 46, "level": -4]) { [] },
            .init(["size": 940, "density": 23, "position": 570, "scatter": 350, "pitch": 3,
                   "shape": 50, "spread": 84, "detune": 0.1, "level": -11]) {
                [Route(.triangle, "level", 2, 0.08)]
            },
            .init(["size": 1240, "density": 19, "position": 970, "scatter": 530, "pitch": 10,
                   "shape": 50, "detune": 0.1, "spread": 96, "level": -14]) {
                [Route(.sine, "level", 3, 0.05)]
            },
            .init(["size": 1650, "density": 14, "position": 1700, "scatter": 520, "pitch": -5,
                   "reverse": 65, "shape": 50, "detune": 0.1, "spread": 74, "level": -12]) {
                [Route(.walk, "spread", 21, 0.16)]
            }),

        Performance("silk tide",
            .init(["size": 1750, "density": 33, "position": 530, "scatter": 440, "shape": 50,
                   "detune": 0.1, "spread": 80, "decay": 35, "level": -5]) {
                [Route(.sine, "level", 3, 0.058)]
            },
            .init(["size": 1940, "density": 23, "position": 2020, "scatter": 1180, "shape": 50,
                   "reverse": 100, "detune": 0.1, "spread": 100, "decay": 47, "level": -9]) {
                [Route(.sine, "level", -3, 0.058)]
            },
            .init(["size": 1080, "density": 28, "position": 3180, "scatter": 1200, "pitch": 12,
                   "shape": 50, "detune": 0.2, "spread": 97, "decay": 18, "level": -16]) {
                [Route(.envelope, "level", -9, 0.7)]
            }),

        Performance("evening snow",
            .init(["size": 145, "density": 26, "position": 25, "scatter": 0, "detune": 0,
                   "spread": 12, "shape": 50, "level": -1.5]) { [] },
            .init(["size": 180, "density": 9, "position": 1480, "scatter": 870, "pitch": 12,
                   "drop": 19, "detune": 0.1, "shape": 50, "spread": 100, "level": -10.5]) {
                [Route(.sine, "density", 0.2, 0.14)]
            },
            .init(["size": 295, "density": 7, "position": 3060, "scatter": 970, "pitch": 19,
                   "reverse": 75, "drop": 34, "shape": 50, "spread": 100, "level": -16.5]) {
                [Route(.walk, "position", 5, 0.25)]
            }),

        Performance("still lake",
            .init(["size": 870, "density": 25, "position": 190, "scatter": 120, "shape": 50,
                   "detune": 0.1, "spread": 56, "level": -4.5]) { [] },
            .init(["size": 1710, "density": 21, "position": 1560, "scatter": 760, "shape": 50,
                   "detune": 0.1, "spread": 92, "senda": 35, "level": -9.5]) {
                [Route(.sine, "spread", 8, 0.04)]
            },
            .init(["size": 1950, "density": 18, "position": 3450, "scatter": 1100, "shape": 50,
                   "detune": 0.1, "spread": 98, "sendb": 42, "reverse": 46, "level": -12.5]) {
                [Route(.triangle, "level", 3, 0.07)]
            },
            .init(["size": 1870, "density": 15, "position": 6260, "scatter": 1480, "shape": 50,
                   "detune": 0.1, "spread": 88, "sendc": 38, "level": -17.5]) {
                [Route(.envelope, "level", -8, 0.6)]
            })
    ]
}
