import XCTest
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import FilmLabCore
@testable import MobileFilmLab

/// Synthetic pixels through the real Core Image kernels and tables. Not evidence of handset image quality.
final class FilmRendererTests: XCTestCase {
    private func jpeg(_ image: CIImage) throws -> Data {
        let cg = try XCTUnwrap(PhotoProcessor().context.createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: PhotoProcessor.colourSpace))
        let data = NSMutableData(), destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cg, [kCGImageDestinationLossyCompressionQuality: 1] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination)); return data as Data
    }
    private func flat(_ r: Int, _ g: Int, _ b: Int, _ size: CGRect) -> CIImage {
        CIImage(color: CIColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255)).cropped(to: size)
    }
    private func shoot(_ image: CIImage, _ settings: FilmSettings, raw: Data? = nil, change: (inout CapturePreferences) -> Void = { _ in }) throws -> ProcessedPhoto {
        var p = CapturePreferences(); p.film = settings; change(&p)
        let frame = PhotoFrame(jpeg: try jpeg(image), raw: raw, metadata: [:], iso: 100, seconds: 0.01, focal: 6, timestamp: Date(timeIntervalSince1970: 1700000000), requestID: 1)
        return try PhotoProcessor().process(PhotoBurst(frames: [frame], pipeline: .original), recipe: Catalogue.load().recipes[0], preferences: p)
    }
    private func pixels(_ photo: ProcessedPhoto) throws -> [UInt8] {
        let image = try XCTUnwrap(PhotoProcessor.upright(XCTUnwrap(photo.data)))
        var bytes = [UInt8](repeating: 0, count: photo.width * photo.height * 4)
        PhotoProcessor().context.render(image, toBitmap: &bytes, rowBytes: photo.width * 4, bounds: image.extent, format: .RGBA8, colorSpace: PhotoProcessor.colourSpace)
        return bytes
    }
    private func mean(_ bytes: [UInt8], _ channel: Int) -> Double {
        var sum = 0; for i in stride(from: channel, to: bytes.count, by: 4) { sum += Int(bytes[i]) }; return Double(sum) / Double(bytes.count / 4)
    }

    func testGreyCardStaysGreyOnEveryStockAndFrameIsThreeByTwo() throws {
        // sRGB 118 is 18% reflectance.
        let card = flat(118, 118, 118, CGRect(x: 0, y: 0, width: 192, height: 256))
        for stock in FilmStock.all {
            let photo = try shoot(card, FilmSettings(stockID: stock.id))
            XCTAssertEqual(photo.width, 170); XCTAssertEqual(photo.height, 256)
            let bytes = try pixels(photo)
            for c in 0..<3 { XCTAssertEqual(mean(bytes, c), 118, accuracy: 4, "\(stock.name) channel \(c)") }
            XCTAssertTrue(photo.note.contains(stock.name)); XCTAssertTrue(photo.note.contains("camera JPEG"))
        }
    }
    func testSavedColoursMatchTheFilmModel() throws {
        let film = FilmPhysics(FilmSettings(stockID: "meridian200d"))
        for rgb in [[200, 90, 60], [60, 130, 80], [50, 80, 180], [230, 220, 200]] {
            let bytes = try pixels(try shoot(flat(rgb[0], rgb[1], rgb[2], CGRect(x: 0, y: 0, width: 160, height: 240)), FilmSettings(stockID: film.stock.id)))
            func scene(_ v: Int) -> Double { FilmPhysics.sceneFromDisplay(FilmPhysics.srgbDecode(Double(v) / 255)) }
            // Halation on a flat field returns the same colour, so the point model applies.
            let out = film.render(SIMD3(scene(rgb[0]), scene(rgb[1]), scene(rgb[2])))
            for c in 0..<3 { XCTAssertEqual(mean(bytes, c), FilmPhysics.srgbEncode(out[c]) * 255, accuracy: 6, "\(rgb) channel \(c)") }
        }
    }
    func testViewfinderTableAgreesWithSavedPhotograph() throws {
        let image = flat(180, 120, 90, CGRect(x: 0, y: 0, width: 160, height: 240)), settings = FilmSettings(stockID: "corner800")
        let saved = try pixels(try shoot(image, settings))
        var live = [UInt8](repeating: 0, count: 160 * 240 * 4)
        PhotoProcessor().context.render(PreviewColourTransform(film: settings).apply(image), toBitmap: &live, rowBytes: 640, bounds: image.extent, format: .RGBA8, colorSpace: PhotoProcessor.colourSpace)
        for c in 0..<3 { XCTAssertEqual(mean(saved, c), mean(live, c), accuracy: 6) }
    }
    func testHalationGlowsRedAroundALight() throws {
        let size = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let lamp = flat(255, 255, 255, CGRect(x: 560, y: 360, width: 80, height: 80)).composited(over: flat(40, 40, 40, size))
        let bytes = try pixels(try shoot(lamp, FilmSettings(stockID: "vacancy800t")))
        func patch(_ x0: Int) -> [Double] {
            (0..<3).map { c in var sum = 0; for y in 380..<420 { for x in x0..<x0 + 3 { sum += Int(bytes[(y * 1200 + x) * 4 + c]) } }; return Double(sum) / 120 }
        }
        let near = patch(642), far = patch(900)
        XCTAssertGreaterThan(near[0], far[0] + 8); XCTAssertGreaterThan(near[0] - near[2], far[0] - far[2] + 8)
    }
    func testGrainIsPresentStrongerOnFastFilmAndNotABrightnessShift() throws {
        func deviation(_ id: String) throws -> Double {
            let bytes = try pixels(try shoot(flat(118, 118, 118, CGRect(x: 0, y: 0, width: 1200, height: 800)), FilmSettings(stockID: id))), m = mean(bytes, 1)
            var sum = 0.0; for i in stride(from: 1, to: bytes.count, by: 4) { sum += pow(Double(bytes[i]) - m, 2) }
            return (sum / Double(bytes.count / 4)).squareRoot()
        }
        let fine = try deviation("meridian200d"), fast = try deviation("corner800")
        XCTAssertGreaterThan(fine, 0.3); XCTAssertGreaterThan(fast, fine * 1.3); XCTAssertLessThan(fast, 25)
    }
    func testUnreadableSensorDataFallsBackToJPEGAndHiddenDNGIsNotSaved() throws {
        let image = flat(118, 118, 118, CGRect(x: 0, y: 0, width: 192, height: 256)), junk = Data([73, 73, 42, 0, 4, 5, 6])
        let photo = try shoot(image, FilmSettings(stockID: "saltpan400"), raw: junk)
        XCTAssertNotNil(photo.data); XCTAssertNil(photo.raw, "A DNG the user did not ask for must not be kept"); XCTAssertTrue(photo.note.contains("camera JPEG"))
        XCTAssertEqual(try shoot(image, FilmSettings(stockID: "saltpan400"), raw: junk) { $0.format = .rawJPEG }.raw, junk)
    }
}
