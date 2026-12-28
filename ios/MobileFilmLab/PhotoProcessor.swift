import Foundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import UIKit
import FilmLabCore

struct ProcessedPhoto {var data:Data?;var raw:Data?;var original:Data?;var width:Int;var height:Int;var note:String}

/// Conventional colour/denoise/detail only. There is no ML model or network-based enhancement.
final class PhotoProcessor {
    static let colourSpace=CGColorSpace(name:CGColorSpace.sRGB)!
    // Explicitly preserve the photograph's alpha. Signed noise in a zero-alpha
    // compositing layer is discarded by Core Image's premultiplication rules.
    private static let grainKernel=CIColorKernel(source:"""
        kernel vec4 filmLabGrain(__sample photograph, float strength, float seed) {
            vec4 rgba = unpremultiply(photograph);
            vec2 position = floor(destCoord()) + vec2(seed, 47.0);
            float noise = fract(sin(dot(position, vec2(12.9898, 78.233))) * 43758.5453);
            float delta = (noise - 0.5) * strength;
            return premultiply(vec4(clamp(rgba.rgb + vec3(delta), 0.0, 1.0), rgba.a));
        }
        """)
    // Noise-aware luminance detail: an unsharp-mask difference with a coring threshold, so differences smaller
    // than the estimated residual noise are left alone and only real edges/texture are lifted. Halo-limited.
    private static let detailKernel=CIColorKernel(source:"""
        kernel vec4 filmLabDetail(__sample photograph, __sample blurred, float amount, float threshold) {
            vec4 rgba = unpremultiply(photograph);
            vec4 soft = unpremultiply(blurred);
            vec3 weights = vec3(0.2126, 0.7152, 0.0722);
            float difference = dot(rgba.rgb, weights) - dot(soft.rgb, weights);
            float cored = sign(difference) * max(abs(difference) - threshold, 0.0);
            float lift = clamp(cored * amount, -0.07, 0.07);
            return premultiply(vec4(clamp(rgba.rgb + vec3(lift), 0.0, 1.0), rgba.a));
        }
        """)
    /// Natural-burst finish: light residual noise reduction, then restrained noise-aware sharpening.
    /// Conventional filters only; strength follows the measured ISO and how many frames were merged.
    static func cleanAndSharpen(_ image:CIImage,iso:Double,frames:Int) throws -> CIImage {
        let extent=image.extent
        var result=image.clampedToExtent().applyingFilter("CINoiseReduction",parameters:["inputNoiseLevel":DetailMath.noiseLevel(iso:iso,frames:frames),"inputSharpness":0.0]).cropped(to:extent)
        let radius=max(0.8,min(2.0,max(extent.width,extent.height)/3000))
        let blurred=result.clampedToExtent().applyingFilter("CIGaussianBlur",parameters:[kCIInputRadiusKey:radius]).cropped(to:extent)
        guard let kernel=detailKernel else {throw FilmError.invalid("Detail renderer unavailable")}
        guard let sharpened=kernel.apply(extent:extent,arguments:[result,blurred,DetailMath.sharpenAmount(iso:iso,frames:frames),DetailMath.sharpenThreshold(iso:iso,frames:frames)]) else {throw FilmError.invalid("Detail renderer failed")}
        result=sharpened
        return result
    }
    static func grain(_ image:CIImage,amount:Double,seed:TimeInterval) throws -> CIImage {
        guard amount>0 else {return image}
        // Coordinate-hash luminance noise has bounded, zero-centred RGB deltas;
        // it never interprets a random image's alpha as a brightness divisor.
        guard let kernel=grainKernel else {throw FilmError.invalid("Grain renderer unavailable")}
        guard let result=kernel.apply(extent:image.extent,arguments:[image,amount*0.014,seed.truncatingRemainder(dividingBy:1000)]) else {throw FilmError.invalid("Grain renderer failed")}
        return result
    }
    let context=CIContext(options:[.workingColorSpace:NSNull(),.outputColorSpace:colourSpace,.cacheIntermediates:false])
    static func upright(_ data:Data)->CIImage? {CIImage(data:data,options:[.applyOrientationProperty:true,.colorSpace:colourSpace])}
    static func matrix(_ image:CIImage,recipe:Recipe,preferences p:CapturePreferences)->CIImage {
        let m=ColourMatrix.recipe(recipe,red:p.red,green:p.green,blue:p.blue).values
        return image.applyingFilter("CIColorMatrix",parameters:[
            "inputRVector":CIVector(x:m[0],y:m[1],z:m[2],w:m[3]),
            "inputGVector":CIVector(x:m[5],y:m[6],z:m[7],w:m[8]),
            "inputBVector":CIVector(x:m[10],y:m[11],z:m[12],w:m[13]),
            "inputAVector":CIVector(x:m[15],y:m[16],z:m[17],w:m[18]),
            "inputBiasVector":CIVector(x:m[4]/255,y:m[9]/255,z:m[14]/255,w:m[19]/255)])
    }
    static func crop(_ image:CIImage,factor:Double)->CIImage {
        guard factor>1 else {return image}
        let e=image.extent,w=floor(e.width/factor),h=floor(e.height/factor)
        return image.cropped(to:CGRect(x:e.midX-w/2,y:e.midY-h/2,width:w,height:h)).transformed(by:CGAffineTransform(translationX:-(e.midX-w/2),y:-(e.midY-h/2)))
    }
    func process(_ burst:PhotoBurst,recipe:Recipe,preferences p:CapturePreferences) throws -> ProcessedPhoto {
        guard let first=burst.frames.first else {throw FilmError.invalid("No camera image")}
        guard p.format.writesJPEG else {guard let raw=first.raw else {throw FilmError.invalid("Camera returned no DNG")};return ProcessedPhoto(data:nil,raw:raw,original:nil,width:0,height:0,note:burst.note+"; recipe is not baked into DNG")}
        guard let jpeg=first.jpeg,let original=Self.upright(jpeg) else {throw FilmError.invalid("JPEG decoder failed; DNG capture, if any, has not been discarded")}
        var image=original,note=burst.note,hdr=false,merged=1
        let natural=burst.pipeline == .naturalBurst
        let fullResolutionCrop=natural && p.burstUsesFullResolutionCrop
        if fullResolutionCrop {note+="; full-resolution single frame for JPEG crop (no burst merge)"}
        else if burst.pipeline != .original {
            if let fallback=burst.fallback {note+="; HDR safety fallback: \(fallback)"}
            else {
                do {let result=try JPEGHDRProcessor(context:context).merge(burst);image=result.image;note+="; \(result.note)";hdr=true;merged=result.frames}
                catch {context.clearCaches();image=original;note+="; HDR safety fallback: \(error.localizedDescription)"}
            }
        }
        if let film=p.film {
            // The film replaces the digital grade, noise reduction, sharpening and grain below.
            let stock=film.stock
            var source=FilmRenderer.Source.cameraJPEG
            if let raw=first.raw,let sensor=FilmRenderer.sensorScene(raw,matching:original) {image=sensor.image;source = .sensor(gain:sensor.gain);note+="; film exposed from linear sensor data"}
            else {note+="; film exposed from the camera JPEG (highlights estimated)"}
            let edge=max(image.extent.width,image.extent.height)
            image=FilmRenderer.frame(Self.crop(image,factor:p.crop))
            if p.crop>1 {note+="; \(String(format:"%0.1f",p.crop))× JPEG-only native-pixel centre crop"}
            image=try FilmRenderer.develop(image,source:source,settings:film,fullLongEdge:edge,seed:first.timestamp.timeIntervalSince1970)
            note+="; simulated film \(stock.name), \(film.pushLabel.lowercased())"
            return try export(image,context:FilmRenderer.context,first:first,jpeg:jpeg,title:stock.name,note:note,preferences:p)
        }
        let isIdentity=ColourMatrix.recipe(recipe,red:p.red,green:p.green,blue:p.blue).isIdentity
        if !natural && !hdr && !p.balanced && p.crop==1 && p.grain==0 && !p.enlarge28 && isIdentity && recipe.sharp<=0 {
            return ProcessedPhoto(data:jpeg,raw:first.raw,original:nil,width:Int(original.extent.width),height:Int(original.extent.height),note:note+"; Original JPEG bytes preserved; no app grade")
        }
        image=Self.crop(image,factor:p.crop)
        if p.crop>1 {note+="; \(String(format:"%0.1f",p.crop))× JPEG-only native-pixel centre crop"}
        if natural {
            // Use the merged reference ISO when available; a fallback single frame gets single-frame strength.
            let iso=(hdr ? burst.shorts.first.flatMap {burst.frames.indices.contains($0) ? burst.frames[$0].iso : nil} : nil) ?? first.iso ?? 100
            image=try Self.cleanAndSharpen(image,iso:iso,frames:merged)
            note+="; natural clean & sharpen (\(merged)-frame noise model)"
        } else if p.balanced && !hdr {
            let iso=first.iso ?? 100,strength=clamp(log2(max(100,iso)/100)/8,0,1)
            image=image.applyingFilter("CINoiseReduction",parameters:["inputNoiseLevel":0.006+strength*0.02,"inputSharpness":0.2])
            image=image.applyingFilter("CIHighlightShadowAdjust",parameters:["inputShadowAmount":0.10+strength*0.06,"inputHighlightAmount":0.95])
            note+="; conventional Balanced NR/tone"
        }
        // Match Android matrix on gamma-encoded sRGB rather than silently grading linear light.
        image=Self.matrix(image,recipe:recipe,preferences:p)
        let detail=max(0,recipe.sharp)
        if detail>0 {image=image.applyingFilter("CISharpenLuminance",parameters:["inputSharpness":Double(detail)*0.12]);note+="; mild luminance sharpening"}
        if p.grain>0 {
            image=try Self.grain(image,amount:Double(p.grain),seed:first.timestamp.timeIntervalSince1970)
            note+="; synthetic luminance grain"
        }
        return try export(image,context:context,first:first,jpeg:jpeg,title:recipe.displayName,note:note,preferences:p)
    }
    private func export(_ graded:CIImage,context:CIContext,first:PhotoFrame,jpeg:Data,title:String,note initialNote:String,preferences p:CapturePreferences) throws -> ProcessedPhoto {
        var image=graded,note=initialNote
        if p.enlarge28 {
            let long=max(image.extent.width,image.extent.height),target=6120/p.crop
            if long<target {image=image.applyingFilter("CILanczosScaleTransform",parameters:[kCIInputScaleKey:target/long,kCIInputAspectRatioKey:1]);note+="; interpolated enlargement, not native detail"}
        }
        let rect=image.extent.integral
        guard rect.width*rect.height<=55000000,let cg=context.createCGImage(image,from:rect,format:.RGBA8,colorSpace:Self.colourSpace) else {throw FilmError.invalid("Image renderer could not allocate the export")}
        let data=NSMutableData()
        guard let destination=CGImageDestinationCreateWithData(data,UTType.jpeg.identifier as CFString,1,nil) else {throw FilmError.invalid("JPEG encoder unavailable")}
        var metadata=first.metadata
        metadata[kCGImagePropertyOrientation as String]=1
        metadata[kCGImagePropertyPixelWidth as String]=cg.width;metadata[kCGImagePropertyPixelHeight as String]=cg.height
        var exif=metadata[kCGImagePropertyExifDictionary as String] as? [String:Any] ?? [:]
        // A helper-backed HDR result retains the safety exposure in EXIF but labels the composite explicitly.
        exif[kCGImagePropertyExifPixelXDimension as String]=cg.width
        exif[kCGImagePropertyExifPixelYDimension as String]=cg.height
        exif[kCGImagePropertyExifUserComment as String]="MobileFilmLab | \(title) | \(note) | Synthetic recipe approximations; no app-added AI"
        metadata[kCGImagePropertyExifDictionary as String]=exif
        var tiff=metadata[kCGImagePropertyTIFFDictionary as String] as? [String:Any] ?? [:]
        tiff[kCGImagePropertyTIFFOrientation as String]=1
        tiff[kCGImagePropertyTIFFSoftware as String]="MobileFilmLab iOS \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "local"))"
        metadata[kCGImagePropertyTIFFDictionary as String]=tiff
        metadata[kCGImageDestinationLossyCompressionQuality as String]=0.98
        CGImageDestinationAddImage(destination,cg,metadata as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {throw FilmError.invalid("JPEG encoding failed")}
        return ProcessedPhoto(data:data as Data,raw:p.format.writesRaw ? first.raw : nil,original:(p.saveOriginal || p.compare) ? jpeg : nil,width:cg.width,height:cg.height,note:note+(p.format.writesRaw && first.raw != nil ? "; DNG bytes unmodified" : ""))
    }
}
