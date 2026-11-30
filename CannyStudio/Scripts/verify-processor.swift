import AppKit

@main struct Verify {
    static func main() throws {
        func image(_ split: Bool) -> CGImage {
            let c = CGContext(data: nil,width: 64,height: 64,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.setFillColor(CGColor(gray: 0,alpha: 1)); c.fill(CGRect(x: 0,y: 0,width: 64,height: 64))
            if split { c.setFillColor(CGColor(gray: 1,alpha: 1)); c.fill(CGRect(x: 32,y: 0,width: 32,height: 64)) }
            return c.makeImage()!
        }
        func bytes(_ image: CGImage) -> [UInt8] { Array(image.dataProvider!.data! as Data) }
        let flat = bytes(try EdgeProcessor.render(image(false),Parameters()))
        precondition(stride(from: 0,to: flat.count,by: 4).allSatisfy { flat[$0] == 0 })
        for aperture in [3,5,7] {
            let p = Parameters(aperture: aperture)
            let edges = bytes(try EdgeProcessor.render(image(true),p))
            let count = stride(from: 0,to: edges.count,by: 4).filter { edges[$0] > 0 }.count
            precondition(count > 0 && count < 256)
            let inverse = bytes(try EdgeProcessor.render(image(true),Parameters(aperture: aperture,invert: true)))
            precondition(stride(from: 0,to: edges.count,by: 4).allSatisfy { Int(edges[$0])+Int(inverse[$0]) == 255 })
        }
        let thin = bytes(try EdgeProcessor.render(image(true),Parameters()))
        let thick = bytes(try EdgeProcessor.render(image(true),Parameters(thickness: 4)))
        let thickInverse = bytes(try EdgeProcessor.render(image(true),Parameters(invert: true,thickness: 4)))
        let pixels = stride(from: 0,to: thin.count,by: 4)
        precondition(pixels.filter { thick[$0] == 255 }.count > pixels.filter { thin[$0] == 255 }.count)
        precondition(pixels.allSatisfy { thin[$0] == 0 || thick[$0] == 255 })
        precondition(pixels.allSatisfy { Int(thick[$0]) + Int(thickInverse[$0]) == 255 })
        let thickFlat = bytes(try EdgeProcessor.render(image(false),Parameters(thickness: 20)))
        precondition(pixels.allSatisfy { thickFlat[$0] == 0 })
        let original = image(true)
        let blended = try EdgeProcessor.render(original,Parameters(blend: 1))
        precondition(bytes(original) == bytes(blended))
        print("PASS: flat image, step edges at apertures 3/5/7, inversion, original blend, thickness expansion and inverted thickness")
    }
}
