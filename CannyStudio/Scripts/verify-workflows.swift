import AppKit

@main struct VerifyWorkflows {
    static func pixels(_ image: CGImage) -> [UInt8] {
        var data = [UInt8](repeating: 0,count: image.width*image.height*4)
        data.withUnsafeMutableBytes { raw in
            let ctx = CGContext(data: raw.baseAddress,width: image.width,height: image.height,bitsPerComponent: 8,bytesPerRow: image.width*4,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image,in: CGRect(x: 0,y: 0,width: image.width,height: image.height))
        }
        return data
    }
    static func main() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root,withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        var files = [URL]()
        let colors: [CGColor] = [CGColor(red: 1,green: 0,blue: 0,alpha: 1),CGColor(red: 0,green: 1,blue: 0,alpha: 1),CGColor(red: 0,green: 0,blue: 1,alpha: 1),CGColor(gray: 1,alpha: 1)]
        for i in 0..<4 {
            let ctx = CGContext(data: nil,width: 8,height: 8,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.setFillColor(colors[i]); ctx.fill(CGRect(x: 0,y: 0,width: 8,height: 8))
            let url = root.appendingPathComponent("input_\(i).png"); try ImageTools.save(ctx.makeImage()!,url); files.append(url)
        }
        var s = GridSettings(); s.columns = 2; s.rows = 2; s.width = 8; s.height = 8
        try await ImageTools.grid(files,settings: s,output: root,progress: { _ in })
        let grid = root.appendingPathComponent("grid_000000.png")
        try await ImageTools.slice(grid,settings: s,output: root,progress: { _ in })
        for i in 0..<4 {
            let sliced = try ImageTools.read(root.appendingPathComponent(String(format: "frame_%06d.png",i)))
            let original = try ImageTools.read(files[i])
            precondition(pixels(sliced) == pixels(original),"Row-major round trip failed")
        }
        s.gridOverlay = true
        try await ImageTools.grid(files,settings: s,output: root,progress: { _ in })
        let overlaid = pixels(try ImageTools.read(grid))
        // Read back the exported PNG pixels. White stripes
        // must occupy exactly one pixel at each boundary, with interiors intact.
        for y in 0..<16 { for x in 0..<16 {
            let i = (y*16+x)*4
            let line = [0,8,15].contains(x) || [0,8,15].contains(y)
            if line { precondition(overlaid[i] == 255 && overlaid[i+1] == 255 && overlaid[i+2] == 255) }
            else {
                let originalIndex = ((y%8)*8+x%8)*4
                let cell = (y < 8 ? 0 : 2) + (x < 8 ? 0 : 1)
                let originalPixels = pixels(try ImageTools.read(files[cell]))
                precondition(Array(overlaid[i..<i+4]) == Array(originalPixels[originalIndex..<originalIndex+4]))
            }
        }}
        for mode in ["Black", "Custom"] {
            s.lineColorMode = mode
            s.customRed = 1; s.customGreen = 0; s.customBlue = 0
            try await ImageTools.grid(files, settings: s, output: root, progress: { _ in })
            let colored = pixels(try ImageTools.read(grid))
            // Compare to an independently drawn swatch in the same color space.
            let swatch = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            swatch.setFillColor(mode == "Black" ? CGColor(gray: 0, alpha: 1) : CGColor(red: 1, green: 0, blue: 0, alpha: 1))
            swatch.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
            let swatchURL = root.appendingPathComponent("swatch.png")
            try ImageTools.save(swatch.makeImage()!, swatchURL)
            let expectedColor = pixels(try ImageTools.read(swatchURL))
            precondition(Array(colored[0..<4]) == expectedColor)
        }
        s.gridOverlay = false
        let ctx = CGContext(data: nil,width: 1401,height: 903,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 0,alpha: 1)); ctx.fill(CGRect(x: 0,y: 0,width: 1401,height: 903))
        ctx.setFillColor(CGColor(gray: 1,alpha: 1)); ctx.fill(CGRect(x: 403,y: 201,width: 533,height: 502))
        let large = root.appendingPathComponent("large.png"); try ImageTools.save(ctx.makeImage()!,large)
        let previewInput = try await StudioState.image(large,time: 0,video: false)
        let exportInput = try await StudioState.image(large,time: 0,video: false)
        precondition(previewInput.width == 1100)
        let p = Parameters(invert: true,thickness: 4)
        let expected = try EdgeProcessor.render(previewInput,p)
        let exported = root.appendingPathComponent("export.png")
        try StudioState.write(EdgeProcessor.render(exportInput,p),to: exported)
        let saved = try ImageTools.read(exported)
        precondition(pixels(expected) == pixels(saved),"Preview/export pixels differ")
        s.columns = 3; s.rows = 2
        try await ImageTools.slice(large,settings: s,output: root,progress: { _ in })
        var widths = 0
        for col in 0..<3 { widths += try ImageTools.read(root.appendingPathComponent(String(format: "frame_%06d.png",col))).width }
        precondition(widths == 1401)
        print("PASS: row-major grid/slice round trip, nondivisible image coverage, preview/export PNG pixel equality, exact 1px grid overlay")
    }
}
