import XCTest
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import FilmLabCore
@testable import MobileFilmLab

final class ProcessingTests:XCTestCase {
    func fixture(width:Int=192,height:Int=256,offset:Int=0,orientation:Int=1)->Data {
        var bytes=[UInt8](repeating:255,count:width*height*4)
        for y in 0..<height {for x in 0..<width {let i=(y*width+x)*4;bytes[i]=UInt8(clamp(30+x%120+offset,0,255));bytes[i+1]=UInt8(clamp(40+y%140+offset,0,255));bytes[i+2]=UInt8(50+(x*y)%100)}}
        let image=CIImage(bitmapData:Data(bytes),bytesPerRow:width*4,size:CGSize(width:width,height:height),format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        let context=PhotoProcessor().context;let cg=context.createCGImage(image,from:image.extent)!
        let data=NSMutableData();let d=CGImageDestinationCreateWithData(data,UTType.jpeg.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(d,cg,[kCGImageDestinationLossyCompressionQuality:1,kCGImagePropertyOrientation:orientation] as CFDictionary);XCTAssertTrue(CGImageDestinationFinalize(d));return data as Data
    }
    func frame(_ data:Data,exposure:Double=0.01,id:Int64=1)->PhotoFrame {PhotoFrame(jpeg:data,raw:nil,metadata:[:],iso:200,seconds:exposure,focal:6,timestamp:Date(timeIntervalSince1970:1700000000),requestID:id)}
    func testNaturalPreservesOriginalBytes() throws {let data=fixture(),r=try Catalogue.load().recipes[0];let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(data)],pipeline:.original),recipe:r,preferences:CapturePreferences());XCTAssertEqual(out.data,data);XCTAssertEqual(out.width,192);XCTAssertEqual(out.height,256)}
    func testCropAppliedExactlyOnceAndExifUpright() throws {
        let data=fixture(),recipe=try Catalogue.load().recipes[0]
        for factor in [1.0,1.5,2.0,3.0] {
            var p=CapturePreferences();p.crop=factor
            let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(data)],pipeline:.original),recipe:recipe,preferences:p)
            XCTAssertEqual(out.width,Int(floor(192/factor)));XCTAssertEqual(out.height,Int(floor(256/factor)))
            let source=try XCTUnwrap(CGImageSourceCreateWithData(try XCTUnwrap(out.data) as CFData,nil))
            let properties=try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any])
            XCTAssertEqual((properties[kCGImagePropertyOrientation as String] as? NSNumber)?.intValue,1)
        }
    }
    func testRAWBytesUnchangedAndNoFakeJPEG() throws {var p=CapturePreferences();p.format = .raw;var f=frame(fixture());let raw=Data([73,73,42,0,4,5,6]);f.raw=raw;let out=try PhotoProcessor().process(PhotoBurst(frames:[f],pipeline:.original),recipe:Catalogue.load().recipes[0],preferences:p);XCTAssertEqual(out.raw,raw);XCTAssertNil(out.data)}
    func testHDRIncompleteFallsBackToSafetyBytes() throws {let data=fixture();let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(data)],pipeline:.smartHDR),recipe:Catalogue.load().recipes[0],preferences:CapturePreferences());XCTAssertEqual(out.data,data);XCTAssertTrue(out.note.contains("fallback"))}
    func testNaturalBurstFallbackStillCleansAndSharpensWithoutChangingSize() throws {
        let data=fixture();let recipe=try Catalogue.load().recipes[0]
        let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(data)],pipeline:.naturalBurst),recipe:recipe,preferences:CapturePreferences())
        XCTAssertNotEqual(out.data,data);XCTAssertEqual(out.width,192);XCTAssertEqual(out.height,256)
        XCTAssertTrue(out.note.contains("fallback"));XCTAssertTrue(out.note.contains("clean & sharpen (1-frame"))
    }
    func testNaturalBurstCropSkipsMergeAndKeepsNativeCropPixels() throws {
        var p=CapturePreferences();p.crop=3
        let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(fixture())],pipeline:.naturalBurst),recipe:Catalogue.load().recipes[0],preferences:p)
        XCTAssertEqual(out.width,64);XCTAssertEqual(out.height,85)
        XCTAssertTrue(out.note.contains("full-resolution single frame"));XCTAssertFalse(out.note.contains("fallback"))
        XCTAssertTrue(out.note.contains("clean & sharpen (1-frame"))
    }
    func testNaturalBurstMergesFramesAndKeepsColourClose() throws {
        let data=fixture();let frames=(0..<6).map {frame(data,id:Int64($0+1))}
        let out=try PhotoProcessor().process(PhotoBurst(frames:frames,shorts:[1,2,3,4,5],pipeline:.naturalBurst),recipe:Catalogue.load().recipes[0],preferences:CapturePreferences())
        XCTAssertTrue(out.note.contains("Natural burst merge: 5 aligned frames"));XCTAssertTrue(out.note.contains("(5-frame"))
        let context=PhotoProcessor().context
        let a=try XCTUnwrap(PhotoProcessor.upright(data)),b=try XCTUnwrap(PhotoProcessor.upright(XCTUnwrap(out.data)))
        var x=[UInt8](repeating:0,count:192*256*4),y=x
        context.render(a,toBitmap:&x,rowBytes:192*4,bounds:a.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        context.render(b,toBitmap:&y,rowBytes:192*4,bounds:b.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        var total=0;for i in stride(from:0,to:x.count,by:4) {for c in 0..<3 {total+=abs(Int(x[i+c])-Int(y[i+c]))}}
        XCTAssertLessThan(Double(total)/Double(192*256*3),10,"Clean & sharpen must stay natural, not restyle the photo")
    }
    func testDetailPassLiftsEdgesButLeavesFlatAreasAlone() throws {
        let w=64,h=32;var bytes=[UInt8](repeating:255,count:w*h*4)
        for y in 0..<h {for x in 0..<w {let v:UInt8=x<w/2 ? 90 : 170;let i=(y*w+x)*4;bytes[i]=v;bytes[i+1]=v;bytes[i+2]=v}}
        let image=CIImage(bitmapData:Data(bytes),bytesPerRow:w*4,size:CGSize(width:w,height:h),format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        let sharp=try PhotoProcessor.cleanAndSharpen(image,iso:100,frames:6)
        var out=[UInt8](repeating:0,count:w*h*4)
        PhotoProcessor().context.render(sharp,toBitmap:&out,rowBytes:w*4,bounds:sharp.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        let row=16*w
        XCTAssertLessThan(Int(out[(row+w/2-1)*4]),90,"Dark side of the edge should get darker");XCTAssertGreaterThan(Int(out[(row+w/2)*4]),170,"Bright side should get brighter")
        XCTAssertLessThanOrEqual(abs(Int(out[(row+5)*4])-90),2);XCTAssertLessThanOrEqual(abs(Int(out[(row+w-6)*4])-170),2)
    }
    func testMatrixUsesSRGBByteMath() throws {
        let cg=CIImage(color:CIColor(red:100.0/255,green:140.0/255,blue:180.0/255)).cropped(to:CGRect(x:0,y:0,width:2,height:2));var recipe=try Catalogue.load().recipes[0];recipe.con=2
        let actual=PhotoProcessor.matrix(cg,recipe:recipe,preferences:CapturePreferences());var bytes=[UInt8](repeating:0,count:16)
        PhotoProcessor().context.render(actual,toBitmap:&bytes,rowBytes:8,bounds:actual.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        let matrix=ColourMatrix.recipe(recipe).values
        for i in 0..<3 {let expected=clamp(Int((Double([100,140,180][i])*matrix[i*5+i]+matrix[i*5+4]).rounded()),0,255);XCTAssertLessThanOrEqual(abs(Int(bytes[i])-expected),2)}
    }
    func testHDRIdentityStripOrientationAndColour() throws {
        let data=fixture();let frames=(0..<4).map {frame(data,id:Int64($0+1))};let burst=PhotoBurst(frames:frames,shorts:[1,2,3],pipeline:.smartHDR)
        let merged=try JPEGHDRProcessor(context:PhotoProcessor().context).merge(burst).image
        let original=try XCTUnwrap(PhotoProcessor.upright(data));let context=PhotoProcessor().context
        var a=[UInt8](repeating:0,count:192*256*4),b=a
        context.render(original,toBitmap:&a,rowBytes:192*4,bounds:original.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        context.render(merged,toBitmap:&b,rowBytes:192*4,bounds:merged.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        for y in [10,79,80,159,160,240] {for x in [5,91,180] {for c in 0..<3 {XCTAssertLessThanOrEqual(abs(Int(a[(y*192+x)*4+c])-Int(b[(y*192+x)*4+c])),2,"Stripe/orientation mismatch at \(x),\(y)")}}}
    }
    func testRotatedExifIsAppliedBeforeCropAndReset() throws {
        var p=CapturePreferences();p.crop=2
        let out=try PhotoProcessor().process(PhotoBurst(frames:[frame(fixture(orientation:6))],pipeline:.original),recipe:Catalogue.load().recipes[0],preferences:p)
        XCTAssertEqual(out.width,128);XCTAssertEqual(out.height,96)
        let decoded=try XCTUnwrap(PhotoProcessor.upright(XCTUnwrap(out.data)))
        XCTAssertEqual(Int(decoded.extent.width),128);XCTAssertEqual(Int(decoded.extent.height),96)
    }

    func testGrainActuallyChangesLuminanceWithoutAlphaDamage() throws {
        let burst=PhotoBurst(frames:[frame(fixture())],pipeline:.original)
        let recipe=try Catalogue.load().recipes[0];var plain=CapturePreferences();plain.crop=1.001
        var grained=plain;grained.grain=3
        let processor=PhotoProcessor()
        let a=try processor.process(burst,recipe:recipe,preferences:plain)
        let b=try processor.process(burst,recipe:recipe,preferences:grained)
        let ia=try XCTUnwrap(PhotoProcessor.upright(XCTUnwrap(a.data))),ib=try XCTUnwrap(PhotoProcessor.upright(XCTUnwrap(b.data)))
        let width=a.width,height=a.height
        var pa=[UInt8](repeating:0,count:width*height*4),pb=pa
        processor.context.render(ia,toBitmap:&pa,rowBytes:width*4,bounds:ia.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        processor.context.render(ib,toBitmap:&pb,rowBytes:width*4,bounds:ib.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        var difference=0.0,signedDifference=0.0;var brighter=0,darker=0
        for p in 0..<width*height {let delta=Double(pb[p*4])-Double(pa[p*4]);difference+=abs(delta);signedDifference+=delta;if delta>1 {brighter+=1};if delta < -1 {darker+=1};XCTAssertEqual(pb[p*4+3],255)}
        XCTAssertGreaterThan(difference/Double(width*height),0.5)
        XCTAssertLessThan(difference/Double(width*height),12)
        XCTAssertLessThan(abs(signedDifference/Double(width*height)),0.8,"Grain must not add a broad brightness cast")
        XCTAssertGreaterThan(brighter,100);XCTAssertGreaterThan(darker,100)
        // Check premultiplication before the JPEG encoder (JPEG itself has no alpha).
        let translucent=CIImage(color:CIColor(red:0.4,green:0.5,blue:0.6,alpha:0.5)).cropped(to:CGRect(x:0,y:0,width:32,height:32))
        let noisy=try PhotoProcessor.grain(translucent,amount:3,seed:47)
        var pixels=[UInt8](repeating:0,count:32*32*4)
        processor.context.render(noisy,toBitmap:&pixels,rowBytes:32*4,bounds:noisy.extent,format:.RGBA8,colorSpace:PhotoProcessor.colourSpace)
        for p in 0..<32*32 {XCTAssertLessThanOrEqual(abs(Int(pixels[p*4+3])-128),1)}
    }

}
