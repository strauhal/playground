import AppKit
import CoreGraphics

struct Parameters: Equatable, Codable, Sendable {
    var low = 50.0
    var high = 150.0
    var blur = 3.0
    var blend = 0.0
    var aperture = 3
    var l2 = false
    var invert = false
    var thickness = 1.0
}

enum EdgeProcessor {
    static func render(_ image: CGImage, _ p: Parameters) throws -> CGImage {
        let w = image.width, h = image.height, n = w * h
        var rgba = [UInt8](repeating: 0, count: n * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let drawn = rgba.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)); return true
        }
        guard drawn else { throw CocoaError(.coderInvalidValue) }
        var gray = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let red = Float(rgba[i*4]) * Float(0.299)
            let green = Float(rgba[i*4+1]) * Float(0.587)
            let blue = Float(rgba[i*4+2]) * Float(0.114)
            gray[i] = red + green + blue
        }
        let radius = Int(p.blur) / 2
        func convolve(_ src: [Float], _ kernel: [Float], _ horizontal: Bool) -> [Float] {
            let r = kernel.count / 2
            var dst = [Float](repeating: 0, count: n)
            for y in 0..<h { for x in 0..<w {
                var value: Float = 0
                for k in kernel.indices {
                    let xx = horizontal ? min(w-1, max(0, x+k-r)) : x
                    let yy = horizontal ? y : min(h-1, max(0, y+k-r))
                    value += src[yy*w+xx] * kernel[k]
                }
                dst[y*w+x] = value
            }}
            return dst
        }
        if radius > 0 {
            let sigma = Float(0.3 * (Double(radius) - 1) + 0.8)
            var kernel = (-radius...radius).map { exp(-Float($0*$0)/(2*sigma*sigma)) }
            let sum = kernel.reduce(0,+); kernel = kernel.map { $0 / sum }
            gray = convolve(convolve(gray, kernel, true), kernel, false)
        }
        let smooth: [Float], derivative: [Float], scale: Float
        switch p.aperture {
        case 5: smooth = [1,4,6,4,1]; derivative = [-1,-2,0,2,1]; scale = 16
        case 7: smooth = [1,6,15,20,15,6,1]; derivative = [-1,-4,-5,0,5,4,1]; scale = 256
        default: smooth = [1,2,1]; derivative = [-1,0,1]; scale = 1
        }
        let gx = convolve(convolve(gray, derivative, true), smooth, false)
        let gy = convolve(convolve(gray, smooth, true), derivative, false)
        var magnitude = [Float](repeating: 0, count: n)
        for i in 0..<n { magnitude[i] = (p.l2 ? hypot(gx[i],gy[i]) : abs(gx[i])+abs(gy[i])) / scale }
        var edges = [UInt8](repeating: 0, count: n)
        var stack = [Int]()
        if w > 2 && h > 2 {
            for y in 1..<h-1 { for x in 1..<w-1 {
                let i = y*w+x, m = magnitude[i]
                var angle = atan2(gy[i],gx[i]) * 180 / .pi
                if angle < 0 { angle += 180 }
                let offset: Int = angle < 22.5 || angle >= 157.5 ? 1 : angle < 67.5 ? w+1 : angle < 112.5 ? w : w-1
                if m > 0 && m >= magnitude[i-offset] && m >= magnitude[i+offset] {
                    if m >= Float(p.high) { edges[i] = 255; stack.append(i) }
                    else if m >= Float(p.low) { edges[i] = 128 }
                }
            }}
        }
        while let i = stack.popLast() {
            let x = i % w, y = i / w
            for dy in -1...1 { for dx in -1...1 {
                let xx = x+dx, yy = y+dy
                if xx >= 0 && xx < w && yy >= 0 && yy < h {
                    let j = yy*w+xx
                    if edges[j] == 128 { edges[j] = 255; stack.append(j) }
                }
            }}
        }
        // Dilate only confirmed edges before inversion and original-image blending.
        let edgeRadius = max(0, min(19, Int(p.thickness) - 1))
        if edgeRadius > 0 {
            var horizontal = [UInt8](repeating: 0, count: n)
            for y in 0..<h { for x in 0..<w {
                for xx in max(0, x-edgeRadius)...min(w-1, x+edgeRadius) {
                    if edges[y*w+xx] == 255 { horizontal[y*w+x] = 255; break }
                }
            }}
            for y in 0..<h { for x in 0..<w {
                edges[y*w+x] = 0
                for yy in max(0, y-edgeRadius)...min(h-1, y+edgeRadius) {
                    if horizontal[yy*w+x] == 255 { edges[y*w+x] = 255; break }
                }
            }}
        }
        for i in 0..<n {
            let edge: Float = (edges[i] == 255) != p.invert ? 255 : 0
            for c in 0..<3 { rgba[i*4+c] = UInt8(max(0,min(255,edge * Float(1-p.blend) + Float(rgba[i*4+c])*Float(p.blend)))) }
            rgba[i*4+3] = 255
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData), let result = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { throw CocoaError(.coderInvalidValue) }
        return result
    }
}
