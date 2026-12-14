import Accelerate
import Foundation

final class SpectralMorph {
    private let size = 2048
    private let hop = 256
    private let order: vDSP_Length = 11
    private let setup: FFTSetup
    private let window: [Float]
    private let sampleRate: Float

    init(sampleRate: Double) throws {
        guard let setup = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2)) else { throw AudioError.conversion }
        self.setup = setup
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: size, isHalfWindow: false)
        self.sampleRate = Float(sampleRate)
    }

    deinit { vDSP_destroy_fftsetup(setup) }

    private func transform(_ real: inout [Float], _ imaginary: inout [Float], inverse: Bool) {
        real.withUnsafeMutableBufferPointer { r in
            imaginary.withUnsafeMutableBufferPointer { i in
                var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                vDSP_fft_zip(setup, &split, 1, order, FFTDirection(inverse ? FFT_INVERSE : FFT_FORWARD))
            }
        }
    }

    private struct Spectrum {
        let power: [Float]
        let phase: [Float]
        let frequency: [Float]
        let energy: Float
    }

    private func analyze(_ source: [Float], center: Int, previous: inout [Float], step: Int) -> Spectrum {
        var real = [Float](repeating: 0, count: size)
        var imaginary = real
        for index in real.indices {
            let position = center - size / 2 + index
            if source.indices.contains(position) { real[index] = source[position] * window[index] }
        }
        transform(&real, &imaginary, inverse: false)
        let bins = 0...size / 2
        let phase = bins.map { atan2(imaginary[$0], real[$0]) }
        let power = bins.map { real[$0] * real[$0] + imaginary[$0] * imaginary[$0] }
        let frequencies = bins.map { bin -> Float in
            let center = 2 * Float.pi * Float(bin) / Float(size)
            guard step > 0 else { return center }
            let residual = phase[bin] - previous[bin] - center * Float(step)
            return center + remainder(residual, 2 * Float.pi) / Float(step)
        }
        previous = phase
        return Spectrum(power: power, phase: phase, frequency: frequencies, energy: power.reduce(0, +))
    }

    private func envelope(_ power: [Float]) -> [Float] {
        var cumulative = [Double](repeating: 0, count: power.count + 1)
        for bin in power.indices { cumulative[bin + 1] = cumulative[bin] + Double(power[bin]) }
        let minimumWidth = Int(170 * Float(size) / sampleRate)
        return power.indices.map { bin in
            let radius = max(3, minimumWidth, bin / 7)
            let lower = max(0, bin - radius)
            let upper = min(power.count, bin + radius + 1)
            return Float((cumulative[upper] - cumulative[lower]) / Double(upper - lower))
        }
    }

    func render(_ a: [Float], _ b: [Float], count: Int) -> [Float] {
        let bins = size / 2 + 1
        let zeros = [Float](repeating: 0, count: bins)
        var previousA = zeros, previousB = zeros, phase = zeros, pastPower = zeros
        var lastA = 0, lastB = 0
        var output = [Float](repeating: 0, count: count)
        var weight = output
        for center in stride(from: 0, to: count + size / 2, by: hop) {
            let progress = min(1, Float(center) / Float(max(1, count - 1)))
            let t = progress * progress * (3 - 2 * progress)
            let centerA = Int(Double(center) * Double(a.count) / Double(count))
            let centerB = Int(Double(center) * Double(b.count) / Double(count))
            let x = analyze(a, center: centerA, previous: &previousA, step: centerA - lastA)
            let y = analyze(b, center: centerB, previous: &previousB, step: centerB - lastB)
            lastA = centerA
            lastB = centerB
            let shapeA = envelope(x.power)
            let shapeB = envelope(y.power)
            let floorA = max(1e-16, x.energy * 0.00001 / Float(bins))
            let floorB = max(1e-16, y.energy * 0.00001 / Float(bins))
            let targetEnergy = (1 - t) * x.energy + t * y.energy
            var power = zeros, frequency = zeros, seed = zeros
            for bin in 0..<bins {
                // Divide each spectrum into a smooth envelope and fine excitation.
                // Apply the shared envelope to both excitations at their original frequencies.
                let a = shapeA[bin] + floorA
                let b = shapeB[bin] + floorB
                let envelopeA = x.energy > 1e-12 ? a : b
                let envelopeB = y.energy > 1e-12 ? b : a
                let shared = exp((1 - t) * log(envelopeA) + t * log(envelopeB))
                let fromA = (1 - t) * x.power[bin] * (shared / a)
                let fromB = t * y.power[bin] * (shared / b)
                let total = fromA + fromB
                power[bin] = total
                if total > 1e-16 {
                    // Use the stronger local excitation as the phase carrier. Averaging its
                    // frequency with the other carrier would reintroduce pitch glides.
                    let useA = fromA >= fromB
                    frequency[bin] = useA ? x.frequency[bin] : y.frequency[bin]
                    seed[bin] = useA ? x.phase[bin] : y.phase[bin]
                }
            }
            let actualEnergy = power.reduce(0, +)
            if actualEnergy > 1e-16 {
                power = vDSP.multiply(min(16, targetEnergy / actualEnergy), power)
            }
            var real = [Float](repeating: 0, count: size)
            var imaginary = real
            for bin in 0..<bins where power[bin] > 1e-16 {
                if pastPower[bin] < power[bin] * 0.015 {
                    phase[bin] = seed[bin]
                } else {
                    phase[bin] = remainder(phase[bin] + Float(hop) * frequency[bin], 2 * Float.pi)
                }
                let magnitude = sqrt(power[bin])
                real[bin] = magnitude * cos(phase[bin])
                if bin > 0, bin < size / 2 {
                    imaginary[bin] = magnitude * sin(phase[bin])
                    real[size - bin] = real[bin]
                    imaginary[size - bin] = -imaginary[bin]
                }
            }
            pastPower = power
            transform(&real, &imaginary, inverse: true)
            for index in real.indices {
                let position = center - size / 2 + index
                if output.indices.contains(position) {
                    output[position] += real[index] * window[index] / Float(size)
                    weight[position] += window[index] * window[index]
                }
            }
        }

        // Bring back the original attack and tail around the two endpoints.
        let anchor = max(1, min(a.count, b.count, count) / 10)
        for index in output.indices {
            output[index] /= max(weight[index], 1e-8)
            let remaining = count - 1 - index
            let distance = min(index, remaining)
            if distance < anchor {
                let fraction = Float(distance) / Float(anchor)
                let mix = fraction * fraction * (3 - 2 * fraction)
                let original = index < remaining ? a[index] : b[b.count - 1 - remaining]
                output[index] = original * (1 - mix) + output[index] * mix
            }
        }
        return output
    }
}
