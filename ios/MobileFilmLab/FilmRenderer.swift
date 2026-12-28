import Foundation
import CoreImage
import UIKit
import FilmLabCore

/// Exposes and develops a photograph on the simulated film in `FilmPhysics`. Conventional optics and sensitometry only:
/// linear light → halation → emulsion (log exposure to density) → grain in density → print.
final class FilmRenderer {
    static let tableSize = 33
    private static let linear = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!
    /// Unlike the digital-look context this one works in linear light, where adding and spreading light is meaningful.
    static let context = CIContext(options: [.workingColorSpace: linear, .workingFormat: CIFormat.RGBAh, .outputColorSpace: PhotoProcessor.colourSpace, .cacheIntermediates: false])

    private static let sceneKernel = CIColorKernel(source: """
        kernel vec4 filmScene(__sample photograph, float gain, float white, float display) {
            vec3 light = max(unpremultiply(photograph).rgb, vec3(0.0));
            float m = 0.82 * white / (white - 1.0);
            vec3 y = min(light, vec3(1.0));
            vec3 restored = y * white * m / (vec3(white + m) - white * y);
            return vec4(mix(light * gain, restored, display), 1.0);
        }
        """)
    // Light that passed through the emulsion and bounced off the film base, plus the log axis of the exposure table.
    private static let exposeKernel = CIColorKernel(source: """
        kernel vec4 filmExpose(__sample scene, __sample scattered, vec3 halation, float grey, float below, float total) {
            vec3 light = (scene.rgb + scattered.rgb * halation) / (vec3(1.0) + halation);
            vec3 stops = log2(max(light, vec3(0.0000001)) / grey);
            return vec4(clamp((stops + below) / total, 0.0, 1.0), 1.0);
        }
        """)
    // Two hashes per layer give a zero-centred triangular distribution stored around 0.5.
    private static let noiseKernel = CIColorKernel(source: """
        vec3 filmHash(vec2 p) {
            vec3 q = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
            q += dot(q, q.yxz + 33.33);
            return fract((q.xxy + q.yzz) * q.zyx);
        }
        kernel vec4 filmNoise(float seed) {
            vec2 p = floor(destCoord());
            return vec4((filmHash(p + vec2(seed, 17.0)) + filmHash(p + vec2(71.0, seed + 113.0))) * 0.5, 1.0);
        }
        """)
    private static let grainKernel = CIColorKernel(source: """
        kernel vec4 filmGrain(__sample developed, __sample noise, float amount, float floorDensity, float span, float top, float mono) {
            vec3 net = developed.rgb * span + floorDensity;
            vec3 p = clamp(net / top, 0.0, 1.0);
            float one = 1.0 / top;
            vec3 shape = sqrt(p * (1.0 - p) / (one * (1.0 - one)));
            vec3 grain = mix(noise.rgb, vec3(noise.g), mono) - 0.5;
            return vec4(clamp((net + grain * amount * shape - floorDensity) / span, 0.0, 1.0), 1.0);
        }
        """)
    /// Standard deviation of the triangular noise written by `noiseKernel`: mean of two uniform values.
    static let noiseDeviation = 1 / 24.0.squareRoot()

    /// Tables take a few hundredths of a second to build and depend only on the loaded film.
    private static let lock = NSLock()
    private static var tables: (settings: FilmSettings, exposure: Data, print: Data)?
    private static func data(_ values: [Float]) -> Data { values.withUnsafeBufferPointer { Data(buffer: $0) } }
    private static func lookup(_ image: CIImage, _ table: Data) -> CIImage {
        image.applyingFilter("CIColorCube", parameters: ["inputCubeDimension": tableSize, "inputCubeData": table])
    }
    private static func cachedTables(_ settings: FilmSettings) -> (exposure: Data, print: Data) {
        lock.lock(); defer { lock.unlock() }
        if let tables, tables.settings == settings { return (tables.exposure, tables.print) }
        let film = FilmPhysics(settings)
        let made = (settings: settings, exposure: data(film.exposureCube(size: tableSize)), print: data(film.printCube(size: tableSize)))
        tables = made; return (made.exposure, made.print)
    }
    static func previewTable(_ settings: FilmSettings) -> Data { data(FilmPhysics(settings).previewCube(size: tableSize)) }

    /// Where the light came from. Sensor data is already linear; a camera JPEG has its highlight squeeze estimated and undone.
    enum Source { case sensor(gain: Double), cameraJPEG }

    /// `fullLongEdge` is the uncropped photograph's long edge: a crop is an enlargement of the same piece of film.
    static func develop(_ image: CIImage, source: Source, settings: FilmSettings, fullLongEdge: Double, seed: Double) throws -> CIImage {
        guard let sceneKernel, let exposeKernel, let noiseKernel, let grainKernel else { throw FilmError.invalid("Film renderer unavailable") }
        let extent = image.extent, film = FilmPhysics(settings), stock = film.stock, table = cachedTables(settings)
        var gain = 1.0, display = 1.0
        if case .sensor(let value) = source { gain = value; display = 0 }
        func required(_ image: CIImage?) throws -> CIImage { guard let image else { throw FilmError.invalid("Film renderer failed") }; return image }

        let scene = try required(sceneKernel.apply(extent: extent, arguments: [image, gain, FilmPhysics.jpegWhite, display]))
        let scattered = scene.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: film.halationSigma(longEdge: fullLongEdge)]).cropped(to: extent)
        let halation = CIVector(x: stock.halation.x, y: stock.halation.y, z: stock.halation.z)
        let exposed = try required(exposeKernel.apply(extent: extent, arguments: [scene, scattered, halation, FilmPhysics.middleGrey, FilmPhysics.stopsBelow, FilmPhysics.stopsTotal]))
        let developed = lookup(exposed, table.exposure)

        // Blurring white noise into clumps lowers its peak but not its large-scale power, which is what the 48 µm figure fixes.
        let margin = 8.0
        var noise = try required(noiseKernel.apply(extent: extent.insetBy(dx: -margin, dy: -margin), arguments: [seed.truncatingRemainder(dividingBy: 997)]))
        let clump = film.grainSigma(longEdge: fullLongEdge)
        if clump > 0.3 { noise = noise.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: clump]) }
        let grained = try required(grainKernel.apply(extent: extent, arguments: [developed, noise.cropped(to: extent), film.grainAmplitude(longEdge: fullLongEdge) / noiseDeviation,
            FilmPhysics.densityFloor, FilmPhysics.densitySpan, stock.range.y, stock.process == .monochrome ? 1.0 : 0.0]))
        // The print table is sRGB-encoded for even precision; return to this context's linear light.
        return lookup(grained, table.print).applyingFilter("CISRGBToneCurveToLinear").cropped(to: extent)
    }

    /// Flat, linear development of the sensor file: no camera tone curve, local tone mapping, sharpening or noise reduction.
    /// Exposure is matched to the companion JPEG from the same shutter press, so the camera's metering is kept.
    static func sensorScene(_ raw: Data, matching jpeg: CIImage) -> (image: CIImage, gain: Double)? {
        guard let filter = CIRAWFilter(imageData: raw, identifierHint: "com.adobe.raw-image") else { return nil }
        filter.boostAmount = 0; filter.boostShadowAmount = 0; filter.extendedDynamicRangeAmount = 1
        if filter.isSharpnessSupported { filter.sharpnessAmount = 0 }
        if filter.isContrastSupported { filter.contrastAmount = 0 }
        if filter.isDetailSupported { filter.detailAmount = 0 }
        if filter.isLocalToneMapSupported { filter.localToneMapAmount = 0 }
        if filter.isLuminanceNoiseReductionSupported { filter.luminanceNoiseReductionAmount = 0 }
        guard let image = filter.outputImage, !image.extent.isInfinite, !image.extent.isEmpty,
              // A disagreement about which way is up must not silently save a sideways photograph.
              (image.extent.width >= image.extent.height) == (jpeg.extent.width >= jpeg.extent.height) else { return nil }
        guard let sceneKernel, let reference = sceneKernel.apply(extent: jpeg.extent, arguments: [jpeg, 1.0, FilmPhysics.jpegWhite, 1.0]),
              let target = averageLight(reference), let measured = averageLight(image), target > 0, measured > 0 else { return nil }
        let gain = pow(target / measured, 2)
        guard gain.isFinite, (0.02...50).contains(gain) else { return nil }
        let origin = image.extent.origin
        return (image.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y)), gain)
    }
    /// Mean of the square root of light, so a small bright window or lamp does not decide the whole exposure.
    private static func averageLight(_ image: CIImage) -> Double? {
        let mean = image.applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.5]).applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: image.extent)])
        var pixel = [Float](repeating: 0, count: 4)
        context.render(mean, toBitmap: &pixel, rowBytes: 16, bounds: CGRect(x: mean.extent.minX, y: mean.extent.minY, width: 1, height: 1), format: .RGBAf, colorSpace: linear)
        let light = 0.2126 * Double(pixel[0]) + 0.7152 * Double(pixel[1]) + 0.0722 * Double(pixel[2])
        return light.isFinite ? light : nil
    }
    /// 3:2, like the frame on 35 mm film.
    static func frame(_ image: CIImage) -> CIImage {
        let e = image.extent, size = FilmFrame.size(width: e.width, height: e.height)
        let x = (e.midX - size.width / 2).rounded(.down), y = (e.midY - size.height / 2).rounded(.down)
        return image.cropped(to: CGRect(x: x, y: y, width: size.width, height: size.height)).transformed(by: CGAffineTransform(translationX: -x, y: -y))
    }
}
