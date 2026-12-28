import XCTest
@testable import FilmLabCore

final class FilmPhysicsTests: XCTestCase {
    private func grey(_ v: Double) -> SIMD3<Double> { SIMD3(repeating: v) }
    private var everyFilm: [FilmPhysics] { FilmStock.all.flatMap { s in [-1, 0, 1, 2].map { FilmPhysics(FilmSettings(stockID: s.id, push: $0)) } } }

    func testStocksAreUniqueAndLayersKeepGreyNeutral() {
        XCTAssertEqual(Set(FilmStock.all.map(\.id)).count, FilmStock.all.count)
        for s in FilmStock.all { for layer in 0..<3 { XCTAssertEqual(s.sensitivity[layer * 3..<layer * 3 + 3].reduce(0, +), 1, accuracy: 1e-9, s.id) } }
    }
    func testMeteredGreyCardPrintsGreyAtEveryDevelopment() {
        for film in everyFilm {
            let shifted = film.render(grey(0.18))
            for c in 0..<3 { XCTAssertEqual(shifted[c], 0.18, accuracy: 1e-9, "\(film.stock.id) push \(film.push)") }
        }
    }
    func testMoreLightNeverPrintsDarkerAndStaysInRange() {
        for film in everyFilm {
            var last = SIMD3<Double>(repeating: -1)
            for step in 0...150 {
                let out = film.render(grey(FilmPhysics.decodeExposure(Double(step) / 150)))
                for c in 0..<3 { XCTAssertGreaterThanOrEqual(out[c], last[c] - 1e-9, film.stock.id); XCTAssertTrue((0...1).contains(out[c])) }
                last = out
            }
        }
    }
    func testHighlightsRollOffInsteadOfClipping() {
        // From two to three stops over grey a digital JPEG is already at 1. The negative still separates them.
        let film = FilmPhysics(FilmSettings(stockID: "meridian200d"))
        let a = film.render(grey(0.72)).y, b = film.render(grey(1.44)).y
        XCTAssertLessThan(b, 0.98); XCTAssertGreaterThan(b - a, 0.05)
    }
    func testSlideHasLessLatitudeThanNegative() {
        func spread(_ id: String) -> Double { let f = FilmPhysics(FilmSettings(stockID: id)); return f.density(grey(5.76)).y - f.density(grey(1.44)).y }
        XCTAssertLessThan(spread("highnoon100"), spread("meridian200d"))
    }
    func testPushingAddsContrastLosesShadowsAndAddsGrain() {
        let box = FilmPhysics(FilmSettings(stockID: "vacancy800t")), pushed = FilmPhysics(FilmSettings(stockID: "vacancy800t", push: 2))
        XCTAssertLessThan(pushed.density(grey(0.01)).y, box.density(grey(0.01)).y)
        XCTAssertGreaterThan(pushed.render(grey(0.36)).y, box.render(grey(0.36)).y)
        XCTAssertGreaterThan(pushed.grainAmplitude(longEdge: 4032), box.grainAmplitude(longEdge: 4032))
        XCTAssertEqual(FilmSettings(stockID: "vacancy800t", push: 1).exposureIndex, 1600)
        XCTAssertEqual(FilmSettings(stockID: "vacancy800t", push: 9).push, 2)
    }
    func testMonochromeFilmHasNoColour() {
        let out = FilmPhysics(FilmSettings(stockID: "ferrotype400")).render(SIMD3(0.8, 0.1, 0.3))
        XCTAssertEqual(out.x, out.y, accuracy: 1e-9); XCTAssertEqual(out.y, out.z, accuracy: 1e-9)
    }
    func testColourFilmKeepsHueOrder() {
        for stock in FilmStock.all where stock.process != .monochrome {
            let out = FilmPhysics(FilmSettings(stockID: stock.id)).render(SIMD3(0.40, 0.15, 0.08))
            XCTAssertGreaterThan(out.x, out.y, stock.id); XCTAssertGreaterThan(out.y, out.z, stock.id)
        }
    }
    func testJPEGSceneEstimateRestoresHighlightsAndPinsGrey() {
        XCTAssertEqual(FilmPhysics.sceneFromDisplay(0), 0, accuracy: 1e-12)
        XCTAssertEqual(FilmPhysics.sceneFromDisplay(0.18), 0.18, accuracy: 1e-9)
        XCTAssertEqual(FilmPhysics.sceneFromDisplay(1), FilmPhysics.jpegWhite, accuracy: 1e-9)
    }
    func testExposureAxisRoundTrips() {
        for v in [0.001, 0.18, 1, 4] { XCTAssertEqual(FilmPhysics.decodeExposure(FilmPhysics.encodeExposure(v)), v, accuracy: v * 1e-9) }
    }
    func testChainedTablesMatchTheModel() {
        // Trilinear lookup, as Core Image does it, must agree with the maths it was built from.
        func sample(_ cube: [Float], _ n: Int, _ v: SIMD3<Double>) -> SIMD3<Double> {
            var out = SIMD3<Double>(); let p = v * Double(n - 1)
            for corner in 0..<8 {
                var weight = 1.0, index = 0, stride = 1
                for c in 0..<3 { let base = min(n - 2, Int(p[c])), f = p[c] - Double(base), up = (corner >> c) & 1; weight *= up == 1 ? f : 1 - f; index += (base + up) * stride; stride *= n }
                for c in 0..<3 { out[c] += weight * Double(cube[index * 4 + c]) }
            }
            return out
        }
        for stock in FilmStock.all {
            let film = FilmPhysics(FilmSettings(stockID: stock.id)), n = 33
            let first = film.exposureCube(size: n), second = film.printCube(size: n)
            XCTAssertEqual(first.count, n * n * n * 4)
            for scene in [grey(0.02), grey(0.18), grey(1), SIMD3(0.5, 0.2, 0.05), SIMD3(0.05, 0.12, 0.4), SIMD3(2, 1.5, 0.9)] {
                let log = SIMD3(FilmPhysics.encodeExposure(scene.x), FilmPhysics.encodeExposure(scene.y), FilmPhysics.encodeExposure(scene.z))
                let actual = sample(second, n, sample(first, n, log)), exact = film.render(scene)
                for c in 0..<3 { XCTAssertEqual(actual[c], FilmPhysics.srgbEncode(exact[c]), accuracy: 0.02, "\(stock.id) \(scene)") }
            }
        }
    }
    func testGrainFollowsApertureAndDensity() {
        let film = FilmPhysics(FilmSettings(stockID: "corner800"))
        XCTAssertEqual(film.grainAmplitude(longEdge: 8000) / film.grainAmplitude(longEdge: 4000), 2, accuracy: 1e-9)
        XCTAssertEqual(film.grainShape(1), 1, accuracy: 1e-9)
        XCTAssertEqual(film.grainShape(0), 0); XCTAssertEqual(film.grainShape(9), 0)
        XCTAssertGreaterThan(film.halationSigma(longEdge: 6000), film.halationSigma(longEdge: 3000))
    }
    func testRollCountsDownAndStopsAtTheEnd() throws {
        var roll = FilmRoll(number: 3, length: 12, settings: FilmSettings(stockID: "saltpan400"))
        XCTAssertEqual((1...12).compactMap { _ in roll.expose() }, Array(1...12))
        XCTAssertTrue(roll.isFinished); XCTAssertNil(roll.expose()); XCTAssertEqual(roll.exposed, 12)
        XCTAssertEqual(try JSONDecoder().decode(FilmRoll.self, from: JSONEncoder().encode(roll)), roll)
        XCTAssertEqual(FilmRoll(number: 1, length: 99, settings: roll.settings).length, 36)
    }
    func testPreferencesSavedBeforeFilmModeStillLoad() throws {
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(CapturePreferences())) as? [String: Any])
        old.removeValue(forKey: "film")
        XCTAssertNil(try JSONDecoder().decode(CapturePreferences.self, from: JSONSerialization.data(withJSONObject: old)).film)
    }
    func testSensorCaptureIsUsedForPlainFilmJPEGsOnly() {
        var p = CapturePreferences(); XCTAssertEqual(p.captureRequest(sensorRAW: true), p)
        p.film = FilmSettings(stockID: "saltpan400")
        let request = p.captureRequest(sensorRAW: true)
        XCTAssertEqual(request.format, .rawJPEG); XCTAssertEqual(request.pipeline, .original)
        XCTAssertEqual(p.captureRequest(sensorRAW: false), p)
        p.crop = 2; XCTAssertEqual(p.captureRequest(sensorRAW: true).format, .jpeg)
        p.crop = 1; p.format = .proRAW; XCTAssertEqual(p.captureRequest(sensorRAW: true).format, .proRAW)
    }
    func testFrameIsThreeByTwoEitherWayUp() {
        XCTAssertTrue(FilmFrame.size(width: 4032, height: 3024) == (4032, 2688))
        XCTAssertTrue(FilmFrame.size(width: 3024, height: 4032) == (2688, 4032))
        XCTAssertTrue(FilmFrame.size(width: 1920, height: 1080) == (1620, 1080))
    }
}
