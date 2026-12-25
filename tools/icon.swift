// swift tools/icon.swift <output 1024 png> : draws the icon at 4x and scales it down.
import AppKit
import Metal
let here = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let src = try! String(contentsOf: here.appendingPathComponent("icon.metal"), encoding: .utf8)
let dev = MTLCreateSystemDefaultDevice()!, lib = try! dev.makeLibrary(source: src, options: nil)
let pd = MTLRenderPipelineDescriptor(); pd.vertexFunction = lib.makeFunction(name: "iconVertex"); pd.fragmentFunction = lib.makeFunction(name: "iconFragment"); pd.colorAttachments[0].pixelFormat = .rgba8Unorm_srgb
let pipe = try! dev.makeRenderPipelineState(descriptor: pd)
let n = 4096, td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm_srgb, width: n, height: n, mipmapped: false); td.usage = [.renderTarget]; td.storageMode = .shared
let tex = dev.makeTexture(descriptor: td)!, rp = MTLRenderPassDescriptor(); rp.colorAttachments[0].texture = tex; rp.colorAttachments[0].loadAction = .clear; rp.colorAttachments[0].storeAction = .store; rp.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
let cb = dev.makeCommandQueue()!.makeCommandBuffer()!, e = cb.makeRenderCommandEncoder(descriptor: rp)!
e.setRenderPipelineState(pipe); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4); e.endEncoding(); cb.commit(); cb.waitUntilCompleted()
var px = [UInt8](repeating: 0, count: n * n * 4); tex.getBytes(&px, bytesPerRow: n * 4, from: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0)
let space = CGColorSpace(name: CGColorSpace.sRGB)!, info = CGImageAlphaInfo.premultipliedLast.rawValue
let big = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: space, bitmapInfo: info)!.makeImage()!
let out = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for (name, s) in [("16", 16), ("16@2x", 32), ("32", 32), ("32@2x", 64), ("128", 128), ("128@2x", 256), ("256", 256), ("256@2x", 512), ("512", 512), ("512@2x", 1024)] {
    // Halve repeatedly so small sizes stay crisp.
    var im = big, w = n
    while w > s { let h = max(s, w / 2); let c = CGContext(data: nil, width: h, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)!; c.interpolationQuality = .high; c.draw(im, in: CGRect(x: 0, y: 0, width: h, height: h)); im = c.makeImage()!; w = h }
    try! NSBitmapImageRep(cgImage: im).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent("icon_\(name).png"))
}
