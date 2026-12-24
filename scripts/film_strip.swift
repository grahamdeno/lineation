// Tiles 24 frames, eight a second, from one moment of a film into a single picture. Used by first-use-audit.yml.
// usage: film_strip film.mp4 startSeconds out.png
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
let gen = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1])))
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: 200, height: 440)
let start = Double(a[2])!, w = 200, h = 440
let ctx = CGContext(data: nil, width: w * 8, height: h * 3, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
for i in 0..<24 {
    let t = CMTime(seconds: start + Double(i) / 8, preferredTimescale: 600)
    guard let f = try? gen.copyCGImage(at: t, actualTime: nil) else { continue }
    ctx.draw(f, in: CGRect(x: (i % 8) * w, y: (2 - i / 8) * h, width: f.width, height: f.height))
}
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[3]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
CGImageDestinationFinalize(d)
