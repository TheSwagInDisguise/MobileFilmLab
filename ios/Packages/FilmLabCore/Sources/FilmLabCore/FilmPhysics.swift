import Foundation

/// A physically motivated photographic film model. Nothing here is a measured profile of a commercial stock.
///
/// Scene light → emulsion layers → characteristic (H&D) curve → dye density → print/scan → display.
/// Halation and grain happen between those steps, so the app renders them between the two lookup tables below.
public struct FilmStock: Identifiable, Equatable, Sendable {
    public enum Process: String, Sendable { case negative, reversal, monochrome }
    public var id: String, name: String, blurb: String
    public var iso: Int
    /// Colour temperature the emulsion is balanced for. Film has no auto white balance.
    public var balanceKelvin: Int
    public var process: Process
    /// How much each layer (rows R, G, B) responds to red, green and blue light. Rows sum to 1, so grey stays grey.
    public var sensitivity: [Double]
    /// Straight-line slope of density against log10 exposure, per layer.
    public var gamma: SIMD3<Double>
    /// log10 exposure relative to mid-grey at which each layer starts responding.
    public var speedPoint: SIMD3<Double>
    /// Density each layer can build above its base before it saturates.
    public var range: SIMD3<Double>
    /// Softness, in log10 exposure, of the toe and shoulder.
    public var toe: Double, shoulder: Double
    /// Development inhibitors: dense layers hold back their neighbours, which restores colour separation.
    public var interlayer: Double
    /// Slope of the print paper (1 for a slide, which is viewed directly).
    public var printGamma: Double
    /// Fraction of light scattered back from the film base into each layer, and its spread on the film.
    public var halation: SIMD3<Double>
    public var halationMillimetres: Double
    /// RMS density fluctuation ×1000 through the standard 48 µm aperture at net density 1, and clump radius.
    public var granularity: Double
    public var grainMicrometres: Double
}

public extension FilmStock {
    static let all: [FilmStock] = [
        FilmStock(id: "meridian200d", name: "Meridian 200D", blurb: "Balanced daylight colour negative. Fine grain, gentle highlights.",
                  iso: 200, balanceKelvin: 5500, process: .negative,
                  sensitivity: [0.86, 0.12, 0.02, 0.07, 0.86, 0.07, 0.01, 0.10, 0.89],
                  gamma: .init(0.62, 0.62, 0.63), speedPoint: .init(-1.40, -1.42, -1.38), range: .init(2.1, 2.1, 2.1),
                  toe: 0.18, shoulder: 0.30, interlayer: 0.09, printGamma: 1.80,
                  halation: .init(0.020, 0.006, 0.001), halationMillimetres: 0.10, granularity: 6, grainMicrometres: 6),
        FilmStock(id: "saltpan400", name: "Saltpan 400", blurb: "Warm, soft portrait negative with a wide exposure latitude.",
                  iso: 400, balanceKelvin: 5500, process: .negative,
                  sensitivity: [0.84, 0.14, 0.02, 0.09, 0.83, 0.08, 0.02, 0.12, 0.86],
                  gamma: .init(0.57, 0.55, 0.52), speedPoint: .init(-1.55, -1.52, -1.48), range: .init(2.0, 2.0, 1.9),
                  toe: 0.24, shoulder: 0.36, interlayer: 0.07, printGamma: 1.75,
                  halation: .init(0.024, 0.008, 0.001), halationMillimetres: 0.11, granularity: 9, grainMicrometres: 8),
        FilmStock(id: "corner800", name: "Corner Store 800", blurb: "Punchy consumer negative. Saturated, contrasty and visibly grainy.",
                  iso: 800, balanceKelvin: 5500, process: .negative,
                  sensitivity: [0.87, 0.11, 0.02, 0.07, 0.87, 0.06, 0.02, 0.10, 0.88],
                  gamma: .init(0.68, 0.66, 0.62), speedPoint: .init(-1.22, -1.27, -1.18), range: .init(2.1, 2.1, 2.0),
                  toe: 0.17, shoulder: 0.26, interlayer: 0.13, printGamma: 1.90,
                  halation: .init(0.030, 0.010, 0.002), halationMillimetres: 0.12, granularity: 14, grainMicrometres: 10),
        FilmStock(id: "vacancy800t", name: "Vacancy 800T", blurb: "Tungsten-balanced, no anti-halation layer. Blue daylight, red glow around lights.",
                  iso: 800, balanceKelvin: 3200, process: .negative,
                  sensitivity: [0.85, 0.13, 0.02, 0.08, 0.84, 0.08, 0.02, 0.10, 0.88],
                  gamma: .init(0.58, 0.58, 0.60), speedPoint: .init(-1.42, -1.42, -1.46), range: .init(2.1, 2.1, 2.1),
                  toe: 0.22, shoulder: 0.32, interlayer: 0.08, printGamma: 1.80,
                  halation: .init(0.180, 0.040, 0.005), halationMillimetres: 0.16, granularity: 13, grainMicrometres: 10),
        FilmStock(id: "highnoon100", name: "High Noon 100", blurb: "Daylight slide film. Deep colour, and it does not forgive overexposure.",
                  iso: 100, balanceKelvin: 5500, process: .reversal,
                  sensitivity: [0.90, 0.09, 0.01, 0.05, 0.90, 0.05, 0.01, 0.07, 0.92],
                  gamma: .init(1.40, 1.40, 1.43), speedPoint: .init(-1.35, -1.35, -1.32), range: .init(3.4, 3.4, 3.4),
                  toe: 0.20, shoulder: 0.16, interlayer: 0.09, printGamma: 1,
                  halation: .init(0.014, 0.004, 0.001), halationMillimetres: 0.09, granularity: 8, grainMicrometres: 6),
        FilmStock(id: "ferrotype400", name: "Ferrotype 400", blurb: "Classic black-and-white negative with crisp, visible silver grain.",
                  iso: 400, balanceKelvin: 5500, process: .monochrome,
                  sensitivity: [0.30, 0.45, 0.25, 0.30, 0.45, 0.25, 0.30, 0.45, 0.25],
                  gamma: .init(repeating: 0.66), speedPoint: .init(repeating: -1.32), range: .init(repeating: 2.2),
                  toe: 0.18, shoulder: 0.30, interlayer: 0, printGamma: 1.85,
                  halation: .init(repeating: 0.018), halationMillimetres: 0.11, granularity: 13, grainMicrometres: 9)
    ]
    static func with(id: String) -> FilmStock { all.first { $0.id == id } ?? all[0] }
}

/// What the whole roll is committed to when it is loaded. Development applies to every frame on it.
public struct FilmSettings: Codable, Equatable, Hashable, Sendable {
    public var stockID: String
    /// Stops of push (+) or pull (−): rate the film faster or slower, then change development to compensate.
    public var push: Int
    public init(stockID: String, push: Int = 0) { self.stockID = stockID; self.push = clamp(push, -1, 2) }
    public var stock: FilmStock { FilmStock.with(id: stockID) }
    public var pushLabel: String { push == 0 ? "Box speed" : push > 0 ? "Push +\(push)" : "Pull −\(-push)" }
    public var exposureIndex: Int { Int((Double(stock.iso) * pow(2, Double(push))).rounded()) }
}

/// A physical roll: a fixed number of frames, one stock, one development. Exposed frames never come back.
public struct FilmRoll: Codable, Equatable, Identifiable, Sendable {
    public static let lengths = [12, 24, 36]
    public var id: Int { number }
    public var number: Int, length: Int, exposed: Int, settings: FilmSettings, loaded: Date
    public init(number: Int, length: Int, settings: FilmSettings, loaded: Date = Date()) {
        self.number = max(1, number); self.length = Self.lengths.contains(length) ? length : 36
        exposed = 0; self.settings = settings; self.loaded = loaded
    }
    public var remaining: Int { max(0, length - exposed) }
    public var isFinished: Bool { remaining == 0 }
    /// Winds on one frame and returns its number, or nil at the end of the roll.
    public mutating func expose() -> Int? {
        guard !isFinished else { return nil }
        exposed += 1; return exposed
    }
}

public struct FilmPhysics: Sendable {
    public static let middleGrey = 0.18
    /// Scene white, in linear light, that a finished camera JPEG has already squeezed down to 1.
    public static let jpegWhite = 4.0
    // Lookup axes: 15 stops of exposure around mid-grey, then net density.
    public static let stopsBelow = 9.0, stopsTotal = 15.0
    public static let densityFloor = -0.4, densitySpan = 4.6
    public let stock: FilmStock
    public let push: Double
    private let gamma: SIMD3<Double>
    private let greyDensity: SIMD3<Double>

    public init(_ settings: FilmSettings) {
        stock = settings.stock; push = Double(clamp(settings.push, -1, 2))
        gamma = stock.gamma * (1 + 0.12 * push)
        // The lab prints so that a correctly metered grey card comes out grey; this also cancels the orange mask.
        let shift = -push * log10(2.0)
        greyDensity = Self.develop(SIMD3(repeating: shift), stock: stock, gamma: gamma)
    }
    /// Linear light → the log axis used by the exposure table.
    public static func encodeExposure(_ linear: Double) -> Double {
        clamp((log2(max(linear, 1e-7) / middleGrey) + stopsBelow) / stopsTotal, 0, 1)
    }
    public static func decodeExposure(_ value: Double) -> Double { middleGrey * pow(2, value * stopsTotal - stopsBelow) }
    /// Approximate inverse of an in-camera tone curve: 0.18 stays 0.18, display white returns to `jpegWhite`.
    public static func sceneFromDisplay(_ linear: Double) -> Double {
        let w = jpegWhite, m = 0.82 * w / (w - 1), y = clamp(linear, 0, 1)
        return y * w * m / (w + m - w * y)
    }
    private static func softplus(_ x: Double, _ width: Double) -> Double {
        let t = x / width
        return t > 30 ? x : t < -30 ? 0 : width * log1p(exp(t))
    }
    /// The characteristic curve: toe, straight line, shoulder, then interlayer inhibition.
    private static func develop(_ logExposure: SIMD3<Double>, stock: FilmStock, gamma: SIMD3<Double>) -> SIMD3<Double> {
        var net = SIMD3<Double>()
        for c in 0..<3 {
            let x = logExposure[c] - stock.speedPoint[c]
            net[c] = gamma[c] * (softplus(x, stock.toe) - softplus(x - stock.range[c] / gamma[c], stock.shoulder))
        }
        let mean = (net.x + net.y + net.z) / 3
        return net + (net - SIMD3(repeating: mean)) * (3 * stock.interlayer)
    }
    /// Net dye/silver density above base for linear scene light.
    public func density(_ scene: SIMD3<Double>) -> SIMD3<Double> {
        let s = stock.sensitivity
        var x = SIMD3<Double>()
        for layer in 0..<3 {
            let light = s[layer * 3] * scene.x + s[layer * 3 + 1] * scene.y + s[layer * 3 + 2] * scene.z
            x[layer] = log10(max(light, 1e-7) / Self.middleGrey) - push * log10(2.0)
        }
        return Self.develop(x, stock: stock, gamma: gamma)
    }
    /// Net density → linear display light, through print paper (or straight through the slide).
    public func display(_ density: SIMD3<Double>) -> SIMD3<Double> {
        // Reflectance runs from paper white (just under 1) to a black limited by surface glare.
        let white = -log10(Self.middleGrey), black = 2.0
        var out = SIMD3<Double>()
        for c in 0..<3 {
            let v = stock.printGamma * (density[c] - greyDensity[c])
            let limit = v >= 0 ? white : black
            out[c] = Self.middleGrey * pow(10, limit * tanh(v / limit))
        }
        return out
    }
    public func render(_ scene: SIMD3<Double>) -> SIMD3<Double> { display(density(scene)) }

    public static func srgbEncode(_ x: Double) -> Double { x <= 0.0031308 ? max(0, x) * 12.92 : 1.055 * pow(min(1, x), 1 / 2.4) - 0.055 }
    public static func srgbDecode(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }

    // MARK: Lookup tables (RGBA float, red fastest, as CIColorCube expects)

    private static func cube(_ size: Int, _ body: (SIMD3<Double>) -> SIMD3<Double>) -> [Float] {
        var values = [Float](); values.reserveCapacity(size * size * size * 4)
        let last = Double(size - 1)
        for b in 0..<size { for g in 0..<size { for r in 0..<size {
            let v = body(SIMD3(Double(r) / last, Double(g) / last, Double(b) / last))
            values.append(Float(clamp(v.x, 0, 1))); values.append(Float(clamp(v.y, 0, 1))); values.append(Float(clamp(v.z, 0, 1))); values.append(1)
        } } }
        return values
    }
    private static func decodeAxis(_ v: SIMD3<Double>) -> SIMD3<Double> { SIMD3(decodeExposure(v.x), decodeExposure(v.y), decodeExposure(v.z)) }
    /// Log exposure → normalised density.
    public func exposureCube(size: Int) -> [Float] {
        Self.cube(size) { (density(Self.decodeAxis($0)) - SIMD3(repeating: Self.densityFloor)) / Self.densitySpan }
    }
    /// Normalised density → sRGB-encoded print.
    public func printCube(size: Int) -> [Float] {
        Self.cube(size) { let out = display($0 * Self.densitySpan + SIMD3(repeating: Self.densityFloor)); return SIMD3(Self.srgbEncode(out.x), Self.srgbEncode(out.y), Self.srgbEncode(out.z)) }
    }
    /// The same film as one table for the live viewfinder: sRGB camera preview → sRGB print, without halation or grain.
    public func previewCube(size: Int) -> [Float] {
        Self.cube(size) {
            func scene(_ v: Double) -> Double { Self.sceneFromDisplay(Self.srgbDecode(v)) }
            let out = render(SIMD3(scene($0.x), scene($0.y), scene($0.z)))
            return SIMD3(Self.srgbEncode(out.x), Self.srgbEncode(out.y), Self.srgbEncode(out.z))
        }
    }

    // MARK: Structure. Sizes are on a 36 mm wide frame, so a crop or a smaller export behaves like a real enlargement.

    public static let frameMillimetres = 36.0
    public func halationSigma(longEdge: Double) -> Double { max(0.5, stock.halationMillimetres * longEdge / Self.frameMillimetres) }
    public func grainSigma(longEdge: Double) -> Double { stock.grainMicrometres / 1000 * longEdge / Self.frameMillimetres }
    /// Density noise for one pixel, before clumping blur. Selwyn's law: fluctuation × √area is constant, so the standard
    /// 48 µm aperture figure sets the noise for any pixel size.
    public func grainAmplitude(longEdge: Double) -> Double {
        let pixel = Self.frameMillimetres * 1000 / max(1, longEdge)
        return stock.granularity / 1000 * (1 + 0.2 * push) * (Double.pi * 24 * 24).squareRoot() / pixel
    }
    /// Relative fluctuation at a net density: random developed grains (binomial), strongest at half coverage, 1 at density 1.
    /// A slide's grains are what was *not* exposed, but p(1−p) is symmetric, so one expression serves both.
    public func grainShape(_ net: Double) -> Double {
        let top = stock.range.y, p = clamp(net / top, 0, 1), one = 1 / top
        return (p * (1 - p) / (one * (1 - one))).squareRoot()
    }
}

public enum FilmFrame {
    /// Centre crop to the 3:2 shape of a 35 mm frame, in either orientation.
    public static func size(width: Double, height: Double) -> (width: Double, height: Double) {
        guard width > 0, height > 0 else { return (width, height) }
        let long = max(width, height), short = min(width, height)
        let l = min(long, (short * 1.5).rounded(.down)), s = min(short, (long / 1.5).rounded(.down))
        return width >= height ? (l, s) : (s, l)
    }
}
