import SwiftUI
import UIKit
import CoreGraphics
import libwebp

@MainActor enum ArtworkRenderer {
    static func textAttributes(_ l: DesignLayer, color: UIColor? = nil, stroke: Bool = false) -> [NSAttributedString.Key:Any] {
        let font = StudioFont.ui(l.font,size:l.size)
        let p = NSMutableParagraphStyle()
        let rtl = l.text.unicodeScalars.first(where:{ CharacterSet.letters.contains($0) }).map{ (0x0600...0x08FF).contains($0.value) } ?? false
        p.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
        switch l.alignment { case .leading: p.alignment = rtl ? .right : .left; case .center: p.alignment = .center; case .trailing: p.alignment = rtl ? .left : .right }
        p.lineSpacing = l.lineSpacing
        p.lineBreakMode = .byWordWrapping
        var attrs: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:color ?? l.color.ui,.paragraphStyle:p]
        if l.tracking != 0 { attrs[.kern] = l.tracking }
        if stroke && l.outlineWidth > 0 { attrs[.strokeColor] = l.outline.ui; attrs[.strokeWidth] = -100*l.outlineWidth/max(1,l.size) }
        return attrs
    }
    static let options: NSStringDrawingOptions = [.usesLineFragmentOrigin,.usesFontLeading]
    static func bounds(_ l: DesignLayer, in d: Design) -> CGRect {
        let width = max(12,l.width*Double(d.width))
        if l.kind != .text {
            let height = max(3,l.height*Double(d.width))
            return CGRect(x:-width/2,y:-height/2,width:width,height:height)
        }
        let text = NSAttributedString(string:l.text.isEmpty ? " " : l.text,attributes:textAttributes(l))
        if let badge = l.badge {
            let px = l.size*badge.horizontal + (l.outlineWidth+(l.outerOutlineWidth ?? 0))*0.5
            let py = l.size*badge.vertical + (l.outlineWidth+(l.outerOutlineWidth ?? 0))*0.5
            let available = max(12,width-px*2)
            let measured = text.boundingRect(with:CGSize(width:available,height:100_000),options:options,context:nil)
            let w = min(width,max(l.size,ceil(measured.width)+px*2+4))
            let h = max(l.size*0.9,ceil(measured.height))+py*2
            return CGRect(x:-w/2,y:-h/2,width:w,height:h)
        }
        let measured = text.boundingRect(with:CGSize(width:width,height:100_000),options:options,context:nil)
        let height = max(l.size*1.15,ceil(measured.height)+l.size*0.23+l.outlineWidth*2)
        return CGRect(x:-width/2,y:-height/2,width:width,height:height)
    }
    private static func badgePath(_ badge: TextBadge, rect: CGRect) -> UIBezierPath {
        switch badge.shape {
        case .capsule: return UIBezierPath(roundedRect:rect,cornerRadius:min(rect.width,rect.height)/2)
        case .rounded: return UIBezierPath(roundedRect:rect,cornerRadius:min(rect.width,rect.height)*max(0,min(0.5,badge.roundness)))
        case .rectangle: return UIBezierPath(rect:rect)
        }
    }
    private static func decorationPath(_ kind:ShapeKind,rect:CGRect) -> UIBezierPath {
        let p=UIBezierPath()
        switch kind {
        case .circle: return UIBezierPath(ovalIn:rect)
        case .rounded: return UIBezierPath(roundedRect:rect,cornerRadius:min(rect.width,rect.height)*0.23)
        case .rectangle: return UIBezierPath(rect:rect)
        case .heart:
            p.move(to:CGPoint(x:0.5,y:0.94))
            p.addCurve(to:CGPoint(x:0.09,y:0.21),controlPoint1:CGPoint(x:0.25,y:0.76),controlPoint2:CGPoint(x:-0.09,y:0.43))
            p.addCurve(to:CGPoint(x:0.5,y:0.26),controlPoint1:CGPoint(x:0.20,y:0.025),controlPoint2:CGPoint(x:0.42,y:0.09))
            p.addCurve(to:CGPoint(x:0.91,y:0.21),controlPoint1:CGPoint(x:0.58,y:0.09),controlPoint2:CGPoint(x:0.80,y:0.025))
            p.addCurve(to:CGPoint(x:0.5,y:0.94),controlPoint1:CGPoint(x:1.09,y:0.43),controlPoint2:CGPoint(x:0.75,y:0.76));p.close()
        case .star,.sparkle,.flower:
            let count=kind == .flower ? 120 : kind == .star ? 10 : 8
            for j in 0..<count {
                let a=Double(j)*2*Double.pi/Double(count)-Double.pi/2
                let radius:Double
                if kind == .flower {radius=0.36+0.12*cos(5*(a+Double.pi/2))}
                else {radius=j.isMultiple(of:2) ? 0.48 : (kind == .star ? 0.23 : 0.115)}
                let q=CGPoint(x:0.5+radius*cos(a),y:0.5+radius*sin(a))
                if j==0 {p.move(to:q)}else{p.addLine(to:q)}
            }
            p.close()
        case .swirl:
            p.move(to:CGPoint(x:0.12,y:0.84));p.addCurve(to:CGPoint(x:0.77,y:0.53),controlPoint1:CGPoint(x:0.97,y:0.99),controlPoint2:CGPoint(x:0.96,y:0.61))
            p.addCurve(to:CGPoint(x:0.32,y:0.54),controlPoint1:CGPoint(x:0.48,y:0.32),controlPoint2:CGPoint(x:0.26,y:0.38))
            p.addCurve(to:CGPoint(x:0.87,y:0.10),controlPoint1:CGPoint(x:0.42,y:0.84),controlPoint2:CGPoint(x:0.94,y:0.62))
        case .rays:
            for (a,b) in [(CGPoint(x:0.14,y:0.77),CGPoint(x:0.43,y:0.56)),(CGPoint(x:0.47,y:0.45),CGPoint(x:0.46,y:0.09)),(CGPoint(x:0.57,y:0.54),CGPoint(x:0.89,y:0.30))] {p.move(to:a);p.addLine(to:b)}
        }
        let shape = (kind == .swirl || kind == .rays) ? UIBezierPath(cgPath:p.cgPath.copy(strokingWithWidth:0.095,lineCap:.round,lineJoin:.round,miterLimit:4)) : p
        shape.apply(CGAffineTransform(scaleX:rect.width,y:rect.height).concatenating(CGAffineTransform(translationX:rect.minX,y:rect.minY)))
        return shape
    }
    private static func strokeText(_ l:DesignLayer,box:CGRect,color:Ink,width:Double) {
        guard width>0 else{return}
        var attrs=textAttributes(l,color:color.ui)
        attrs[.strokeColor]=color.ui;attrs[.strokeWidth] = -100*width/max(1,l.size)
        NSAttributedString(string:l.text,attributes:attrs).draw(with:box,options:options,context:nil)
    }
    private static func drawEmoji(_ l:DesignLayer,box:CGRect) {
        let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
        guard box.width>0,box.height>0,box.width*box.height<4_000_000 else{return}
        let image=UIGraphicsImageRenderer(size:box.size,format:format).image{ctx in
            let local=CGRect(origin:.zero,size:box.size)
            NSAttributedString(string:l.text,attributes:textAttributes(l)).draw(with:local,options:options,context:nil)
            if l.gloss == true {ctx.cgContext.setBlendMode(.sourceAtop);glossy(ctx.cgContext,rect:local)}
        }
        func outline(_ ink:Ink,_ radius:Double) {
            guard radius>0 else{return}
            let mask=image.withTintColor(ink.ui,renderingMode:.alwaysOriginal)
            for ring in [0.5,1.0] {
                for j in 0..<16 {
                    let a=Double(j)*Double.pi/8
                    mask.draw(in:box.offsetBy(dx:cos(a)*radius*ring,dy:sin(a)*radius*ring))
                }
            }
        }
        if let outer=l.outerOutlineWidth,outer>0 {outline(l.outerOutline ?? .black,l.outlineWidth+outer)}
        outline(l.outline,l.outlineWidth)
        image.draw(in:box)
    }
    private static func stitch(_ badge:TextBadge,rect:CGRect) {
        guard badge.stitched == true,rect.width>16,rect.height>16 else{return}
        let inset=max(4,min(rect.width,rect.height)*0.075)
        let seam=badgePath(badge,rect:rect.insetBy(dx:inset,dy:inset))
        let dash:[CGFloat]=[max(3,inset*0.85),max(2,inset*0.55)]
        seam.setLineDash(dash,count:dash.count,phase:0);seam.lineWidth=max(1,inset*0.22)
        UIColor.white.withAlphaComponent(0.75).setStroke();seam.stroke()
    }
    private static func glossy(_ cg:CGContext,rect:CGRect) {
        guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[UIColor.white.withAlphaComponent(0.42).cgColor,UIColor.white.withAlphaComponent(0).cgColor] as CFArray,locations:[0,1]) else{return}
        cg.drawLinearGradient(g,start:CGPoint(x:rect.minX,y:rect.minY),end:CGPoint(x:rect.minX,y:rect.midY),options:[])
    }
    static func transform(_ l: DesignLayer, in d: Design) -> CGAffineTransform {
        CGAffineTransform(translationX:l.x*Double(d.width),y:l.y*Double(d.height))
            .rotated(by:l.rotation * .pi / 180).scaledBy(x:l.scale,y:l.scale)
    }
    static func hit(_ point: CGPoint, in d: Design) -> UUID? {
        for l in d.layers.reversed() where !l.hidden && !l.locked {
            let local = point.applying(transform(l,in:d).inverted())
            if bounds(l,in:d).insetBy(dx:-16,dy:-16).contains(local) { return l.id }
        }
        return nil
    }
    static func gradient(_ cg: CGContext, rect: CGRect, from: Ink, to: Ink) {
        if let g = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[from.ui.cgColor,to.ui.cgColor] as CFArray,locations:[0,1]) {
            cg.drawLinearGradient(g,start:CGPoint(x:rect.minX,y:rect.minY),end:CGPoint(x:rect.maxX,y:rect.maxY),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        }
    }
    static func draw(_ d: Design, in cg: CGContext, store: StudioStore, transparent: Bool? = nil, selected: UUID? = nil) {
        UIGraphicsPushContext(cg); defer { UIGraphicsPopContext() }
        cg.saveGState(); defer { cg.restoreGState() }
        let board = CGRect(origin:.zero,size:d.size)
        cg.clip(to:board)
        if !(transparent ?? d.transparent) {
            if d.backgroundGradient { gradient(cg,rect:board,from:d.background,to:d.background2) }
            else { cg.setFillColor(d.background.ui.cgColor); cg.fill(board) }
            if let image = store.image(d.backgroundImage) { drawPhoto(image,in:board,fill:true,cg:cg) }
        }
        for l in d.layers where !l.hidden {
            cg.saveGState()
            cg.concatenate(transform(l,in:d))
            let rect = bounds(l,in:d)
            cg.setAlpha(l.opacity)
            if l.shadowRadius > 0 { cg.setShadow(offset:CGSize(width:l.shadowX,height:l.shadowY),blur:l.shadowRadius,color:l.shadow.ui.cgColor) }
            cg.beginTransparencyLayer(auxiliaryInfo:nil)
            switch l.kind {
            case .text:
                let attributed = NSAttributedString(string:l.text,attributes:textAttributes(l))
                var box = rect.insetBy(dx:0,dy:l.size*0.06)
                if let badge = l.badge {
                    let path = badgePath(badge,rect:rect)
                    cg.saveGState(); path.addClip()
                    if badge.gradient { gradient(cg,rect:rect,from:badge.color,to:badge.secondary) }
                    else { badge.color.ui.setFill(); path.fill() }
                    cg.restoreGState()
                    if badge.borderWidth > 0 { badge.border.ui.setStroke(); path.lineWidth = badge.borderWidth; path.stroke() }
                    stitch(badge,rect:rect)
                    box = rect.insetBy(dx:l.size*badge.horizontal,dy:l.size*badge.vertical)
                }
                let measured = attributed.boundingRect(with:CGSize(width:box.width,height:100_000),options:options,context:nil)
                if measured.height < box.height { box.origin.y += (box.height-measured.height)/2; box.size.height = measured.height+1 }

                if l.emojiSticker == true {
                    drawEmoji(l,box:box)
                    break
                }
                if let outer=l.outerOutlineWidth,outer>0 {
                    strokeText(l,box:box,color:l.outerOutline ?? .black,width:l.outlineWidth+outer)
                }
                if l.outlineWidth > 0 {
                    strokeText(l,box:box,color:l.outline,width:l.outlineWidth)
                }
                if l.gradient {
                    // Mask gradient by the glyph alpha, leaving the stroke untouched.
                    let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false
                    let size = box.size
                    if size.width > 0 && size.height > 0 && size.width*size.height < 16_000_000 {
                        let image = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
                            let local = CGRect(origin:.zero,size:size)
                            NSAttributedString(string:l.text,attributes:textAttributes(l,color:.white)).draw(with:local,options:options,context:nil)
                            ctx.cgContext.setBlendMode(.sourceIn)
                            gradient(ctx.cgContext,rect:local,from:l.color,to:l.secondary)
                            if l.gloss == true {ctx.cgContext.setBlendMode(.sourceAtop);glossy(ctx.cgContext,rect:local)}
                        }
                        image.draw(in:box)
                    } else { attributed.draw(with:box,options:options,context:nil) }
                } else { attributed.draw(with:box,options:options,context:nil) }
            case .photo:
                if let image = store.image(l.image) {
                    if let badge = l.badge {
                        let bg = rect.insetBy(dx:-max(1,l.size*badge.horizontal*0.45),dy:-max(1,l.size*badge.vertical*0.45))
                        let path = badgePath(badge,rect:bg)
                        cg.saveGState();path.addClip()
                        if badge.gradient {gradient(cg,rect:bg,from:badge.color,to:badge.secondary)}
                        else {badge.color.ui.setFill();path.fill()}
                        cg.restoreGState()
                        if badge.borderWidth > 0 {badge.border.ui.setStroke();path.lineWidth=badge.borderWidth;path.stroke()}
                    }
                    if l.outlineWidth > 0 {
                        let outline = image.withTintColor(l.outline.ui,renderingMode:.alwaysOriginal)
                        for i in 0..<12 {
                            let angle=Double(i)*Double.pi/6
                            let shifted=rect.offsetBy(dx:cos(angle)*l.outlineWidth,dy:sin(angle)*l.outlineWidth)
                            drawPhoto(outline,in:shifted,fill:false,cg:cg)
                        }
                    }
                    if l.artworkTint == true {
                        if l.gradient {
                            let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
                            let local=CGRect(origin:.zero,size:rect.size)
                            if local.width > 0 && local.height > 0 && local.width*local.height < 4_000_000 {
                                let colored=UIGraphicsImageRenderer(size:local.size,format:format).image {ctx in
                                    drawPhoto(image,in:local,fill:false,cg:ctx.cgContext)
                                    ctx.cgContext.setBlendMode(.sourceIn)
                                    gradient(ctx.cgContext,rect:local,from:l.color,to:l.secondary)
                                }
                                colored.draw(in:rect)
                            }else{drawPhoto(image.withTintColor(l.color.ui,renderingMode:.alwaysOriginal),in:rect,fill:false,cg:cg)}
                        }else{drawPhoto(image.withTintColor(l.color.ui,renderingMode:.alwaysOriginal),in:rect,fill:false,cg:cg)}
                    }else{drawPhoto(image,in:rect,fill:false,cg:cg)}
                }
            case .shape:
                let path=decorationPath(l.shape,rect:rect)
                path.lineJoinStyle = .round;path.lineCapStyle = .round
                if let outer=l.outerOutlineWidth,outer>0 {
                    (l.outerOutline ?? .white).ui.setStroke();path.lineWidth=l.outlineWidth+outer*2;path.stroke()
                }
                cg.saveGState(); path.addClip()
                if l.gradient { gradient(cg,rect:rect,from:l.color,to:l.secondary) }
                else { l.color.ui.setFill(); path.fill() }
                if l.gloss == true {glossy(cg,rect:rect)}
                if l.shape == .flower {
                    let r=min(rect.width,rect.height)*0.15
                    UIColor(red:1,green:0.78,blue:0.24,alpha:1).setFill()
                    UIBezierPath(ovalIn:CGRect(x:rect.midX-r,y:rect.midY-r,width:r*2,height:r*2)).fill()
                }
                cg.restoreGState()
                if l.outlineWidth > 0 { l.outline.ui.setStroke(); path.lineWidth = l.outlineWidth; path.stroke() }
            }
            cg.endTransparencyLayer()
            cg.restoreGState()
        }
        if let l = d.layers.first(where:{$0.id == selected && !$0.hidden}) {
            cg.saveGState(); cg.concatenate(transform(l,in:d))
            let r = bounds(l,in:d).insetBy(dx:-5,dy:-5)
            cg.setStrokeColor(UIColor.systemTeal.cgColor); cg.setLineWidth(3/max(0.1,l.scale)); cg.setLineDash(phase:0,lengths:[12,7]); cg.stroke(r); cg.setLineDash(phase:0,lengths:[])
            cg.setFillColor(UIColor.white.cgColor)
            for p in [CGPoint(x:r.minX,y:r.minY),CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.minX,y:r.maxY),CGPoint(x:r.maxX,y:r.maxY)] {
                let s = 15/max(0.1,l.scale); let handle = CGRect(x:p.x-s/2,y:p.y-s/2,width:s,height:s); cg.fillEllipse(in:handle); cg.strokeEllipse(in:handle)
            }
            cg.restoreGState()
        }
    }
    static func drawPhoto(_ image: UIImage,in rect: CGRect,fill: Bool,cg: CGContext) {
        guard image.size.width > 0 && image.size.height > 0 else { return }
        let sx = rect.width/image.size.width, sy = rect.height/image.size.height
        let s = fill ? max(sx,sy) : min(sx,sy)
        let w = image.size.width*s,h = image.size.height*s
        cg.saveGState(); cg.clip(to:rect)
        image.draw(in:CGRect(x:rect.midX-w/2,y:rect.midY-h/2,width:w,height:h)); cg.restoreGState()
    }
    static func image(_ d: Design, store: StudioStore, scale: CGFloat = 1, transparent: Bool? = nil) -> UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false
        let output = CGSize(width:d.size.width*scale,height:d.size.height*scale)
        return UIGraphicsImageRenderer(size:output,format:format).image { ctx in
            ctx.cgContext.scaleBy(x:scale,y:scale); draw(d,in:ctx.cgContext,store:store,transparent:transparent)
        }
    }
    static func sticker(_ d: Design, store: StudioStore, fill: CGFloat = 0.96, trim: Bool = true) -> UIImage {
        // Render at a higher resolution, then trim only transparent pixels. A deliberately
        // colored canvas remains intact, while a small phrase can use nearly all 512px.
        let scale = 1024/max(d.size.width,d.size.height)
        let artwork = image(d,store:store,scale:scale,transparent:d.transparent)
        return normalizedSticker(artwork,fill:fill,trim:trim && d.transparent)
    }
    static func alphaBounds(_ image: CGImage) -> CGRect? {
        let w = image.width,h = image.height
        guard w > 0 && h > 0 && w*h <= 16_000_000 else { return nil }
        var bytes = [UInt8](repeating:0,count:w*h*4)
        let success = bytes.withUnsafeMutableBytes { data -> Bool in
            guard let cg = CGContext(data:data.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {return false}
            cg.draw(image,in:CGRect(x:0,y:0,width:w,height:h)); return true
        }
        guard success else { return nil }
        var minX=w,minY=h,maxX = -1,maxY = -1
        for y in 0..<h { for x in 0..<w where bytes[(y*w+x)*4+3] > 4 {
            minX=min(minX,x);minY=min(minY,y);maxX=max(maxX,x);maxY=max(maxY,y)
        } }
        guard maxX >= minX && maxY >= minY else { return nil }
        return CGRect(x:minX,y:minY,width:maxX-minX+1,height:maxY-minY+1)
    }
    static func normalizedSticker(_ source: UIImage, fill: CGFloat = 0.96, trim: Bool = true) -> UIImage {
        var input = source
        if trim, let cg = source.cgImage, let alpha = alphaBounds(cg) {
            let padded = alpha.insetBy(dx:-2,dy:-2).intersection(CGRect(x:0,y:0,width:cg.width,height:cg.height))
            if let cropped = cg.cropping(to:padded) { input = UIImage(cgImage:cropped) }
        }
        let format = UIGraphicsImageRendererFormat();format.scale = 1;format.opaque = false
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image { _ in
            let extent = 512*min(0.96,max(0.35,fill))
            let s = extent/max(1,max(input.size.width,input.size.height))
            let w=input.size.width*s,h=input.size.height*s
            input.draw(in:CGRect(x:(512-w)/2,y:(512-h)/2,width:w,height:h))
        }
    }
    static func messagesPNG(_ source: UIImage) -> Data? {
        for dimension in [512,400,320,240] {
            let format = UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
            let side = CGFloat(dimension)
            let ui = UIGraphicsImageRenderer(size:CGSize(width:side,height:side),format:format).image { _ in
                source.draw(in:CGRect(x:0,y:0,width:side,height:side))
            }
            if let png = ui.pngData(),png.count <= 500_000 {return png}
        }
        return nil
    }
    enum ExportType: String, CaseIterable, Identifiable { case png = "PNG", jpeg = "JPEG", pdf = "PDF"; var id: String { rawValue } }
    static func export(_ type: ExportType, design: Design, store: StudioStore, scale: CGFloat, transparent: Bool) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let url = dir.appendingPathComponent("ArabicFont").appendingPathExtension(type == .jpeg ? "jpg" : type.rawValue.lowercased())
        switch type {
        case .png:
            guard let data = image(design,store:store,scale:scale,transparent:transparent).pngData() else { throw StudioError.invalidExport }; try data.write(to:url)
        case .jpeg:
            let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
            let size = CGSize(width:design.size.width*scale,height:design.size.height*scale)
            let output = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
                UIColor.white.setFill(); ctx.fill(CGRect(origin:.zero,size:size))
                ctx.cgContext.scaleBy(x:scale,y:scale); draw(design,in:ctx.cgContext,store:store,transparent:transparent)
            }
            guard let data = output.jpegData(compressionQuality:0.96) else { throw StudioError.invalidExport }; try data.write(to:url)
        case .pdf:
            let bounds = CGRect(origin:.zero,size:design.size)
            let pdf = UIGraphicsPDFRenderer(bounds:bounds)
            try pdf.writePDF(to:url) { ctx in ctx.beginPage(); draw(design,in:ctx.cgContext,store:store,transparent:transparent) }
        }
        return url
    }
}

struct ArtworkView: UIViewRepresentable {
    let design: Design
    let store: StudioStore
    var selected: UUID? = nil
    func makeUIView(context:Context) -> Surface { let v = Surface(); v.backgroundColor = .clear; v.isOpaque = false; v.contentMode = .redraw; v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ view:Surface,context:Context) { view.design = design; view.store = store; view.selected = selected; view.setNeedsDisplay() }
    final class Surface: UIView {
        var design: Design?
        weak var store: StudioStore?
        var selected: UUID?
        override func draw(_ rect: CGRect) {
            guard let design,let store, let cg = UIGraphicsGetCurrentContext(),bounds.width > 0,bounds.height > 0 else { return }
            cg.scaleBy(x:bounds.width/design.size.width,y:bounds.height/design.size.height)
            ArtworkRenderer.draw(design,in:cg,store:store,selected:selected)
        }
    }
}

@MainActor enum StickerTransfer {
    // WhatsApp static stickers are always 512x512 and <=100 KB. Compress
    // the alpha plane as well as the RGB plane: complex calligraphy can have
    // an expensive alpha channel even when the RGB quality is very low.
    static let byteLimit = 99_500
    static func webp(_ image: UIImage) throws -> Data {
        guard let cg = image.cgImage, cg.width == 512, cg.height == 512 else {throw StudioError.invalidImage}
        return try encodeSticker(cg)
    }
    nonisolated static func encodeSticker(_ cg: CGImage) throws -> Data {
        let w = cg.width, h = cg.height
        guard w == 512 && h == 512 else {throw StudioError.invalidImage}
        var original = [UInt8](repeating:0,count:w*h*4)
        let rendered = original.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data:buffer.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {return false}
            ctx.draw(cg,in:CGRect(x:0,y:0,width:w,height:h));return true
        }
        guard rendered else {throw StudioError.invalidImage}
        // Convert the premultiplied CoreGraphics buffer to straight RGBA.
        for i in stride(from:0,to:original.count,by:4) {
            let a=Int(original[i+3])
            if a == 0 { original[i]=0;original[i+1]=0;original[i+2]=0 }
            else if a < 255 {for c in 0..<3 {original[i+c]=UInt8(min(255,(Int(original[i+c])*255+a/2)/a))}}
        }
        func encode(_ pixels:[UInt8],quality:Float?)->Data? {
            var ptr:UnsafeMutablePointer<UInt8>?
            let n=pixels.withUnsafeBufferPointer { buffer in
                if let quality {return WebPEncodeRGBA(buffer.baseAddress,Int32(w),Int32(h),Int32(w*4),quality,&ptr)}
                return WebPEncodeLosslessRGBA(buffer.baseAddress,Int32(w),Int32(h),Int32(w*4),&ptr)
            }
            guard let ptr else{return nil}
            defer{WebPFree(ptr)}
            guard n > 0 && n <= 99_500 else{return nil}
            return Data(bytes:ptr,count:n)
        }
        if let data=encode(original,quality:nil){return data}
        for q:Float in [97,90,82,72,60,48] {if let data=encode(original,quality:q){return data}}
        // Keep the same pixel dimensions and artwork position. Gradually reduce
        // alpha precision before considering any spatial simplification.
        for levels in [64,32,16,8,4,2] {
            var pixels=original
            let steps=levels-1
            for i in stride(from:0,to:pixels.count,by:4) {
                let a=Int(pixels[i+3])
                let quantized=((a*steps+127)/255*255+steps/2)/steps
                pixels[i+3]=UInt8(quantized)
                if quantized == 0 {pixels[i]=0;pixels[i+1]=0;pixels[i+2]=0}
            }
            if let data=encode(pixels,quality:nil){return data}
            for q:Float in [95,82,65,45,25,10,1] {if let data=encode(pixels,quality:q){return data}}
        }
        // Rare worst-case fallback for photographic/noisy assets. Average
        // neighboring pixels while retaining a full 512x512 canvas and alpha.
        for block in [2,3,4,6,8,16] {
            var pixels=original
            for y in stride(from:0,to:h,by:block) {
                for x in stride(from:0,to:w,by:block) {
                    var sumA=0,sr=0,sg=0,sb=0,n=0
                    for yy in y..<min(h,y+block) {for xx in x..<min(w,x+block) {
                        let i=(yy*w+xx)*4,a=Int(original[i+3])
                        sumA += a;sr += Int(original[i])*a;sg += Int(original[i+1])*a;sb += Int(original[i+2])*a;n += 1
                    }}
                    let a=UInt8(sumA/max(1,n)),r=UInt8(sr/max(1,sumA)),g=UInt8(sg/max(1,sumA)),b=UInt8(sb/max(1,sumA))
                    for yy in y..<min(h,y+block) {for xx in x..<min(w,x+block) {
                        let i=(yy*w+xx)*4;pixels[i]=r;pixels[i+1]=g;pixels[i+2]=b;pixels[i+3]=a
                    }}
                }
            }
            if let data=encode(pixels,quality:nil){return data}
            for q:Float in [95,75,50,25,5] {if let data=encode(pixels,quality:q){return data}}
        }
        throw StudioError.stickerSize
    }
    static func preparedImage(_ source:UIImage, maximize:Bool = true, whiteOutline:Bool = false)->UIImage {
        let image:UIImage
        if maximize {image=ArtworkRenderer.normalizedSticker(source,fill:whiteOutline ? 0.94 : 0.96,trim:true)}
        else if source.cgImage?.width == 512 && source.cgImage?.height == 512 {image=source}
        else {image=ArtworkRenderer.normalizedSticker(source,fill:0.94,trim:false)}
        guard whiteOutline else{return image}
        let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image{_ in
            let edge=image.withTintColor(.white,renderingMode:.alwaysOriginal)
            for index in 0..<16 {
                let angle=Double(index)*Double.pi/8
                edge.draw(in:CGRect(x:cos(angle)*2.5,y:sin(angle)*2.5,width:512,height:512))
            }
            image.draw(in:CGRect(x:0,y:0,width:512,height:512))
        }
    }
    static func stickerEntry(_ title:String, data:Data)->[String:Any] {
        ["image_data":data.base64EncodedString(),"emojis":["✨"],"accessibility_text":String(title.prefix(100))]
    }
    static func packJSON(_ images:[[String:Any]],title:String,icon:UIImage,identifier:String = UUID().uuidString)throws->Data {
        let cleaned=title.trimmingCharacters(in:.whitespacesAndNewlines)
        let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
        let tray=UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:format).image{_ in
            icon.draw(in:CGRect(x:0,y:0,width:96,height:96))
        }
        guard let png=tray.pngData(),png.count <= 50_000 else{throw StudioError.invalidExport}
        let json:[String:Any]=["identifier":identifier,"name":String((cleaned.isEmpty ? "iRaMzi Stickers" : cleaned).prefix(100)),"publisher":"iRaMzi","tray_image":png.base64EncodedString(),"animated_sticker_pack":false,"stickers":images]
        return try JSONSerialization.data(withJSONObject:json)
    }
    // The public WhatsApp pack protocol requires 3–30 stickers. Optional
    // completion is transient: never create duplicate projects or sticker records.
    static func packArtwork(_ items:[StickerRecord],store:StudioStore,complete:Bool) throws -> [(String,UIImage)] {
        guard (1...30).contains(items.count), complete || items.count >= 3 else {throw StudioError.stickerCount}
        var result:[(String,UIImage)] = try items.map { item in
            guard let image=store.stickerImage(item) else {throw StudioError.invalidImage}
            return (item.title,image)
        }
        if complete && result.count < 3 {
            let used=Set(items.map(\.title))
            for design in Design.dhikrSingles() where !used.contains(design.title) {
                if result.count >= 3 {break}
                result.append((design.title,ArtworkRenderer.sticker(design,store:store)))
            }
        }
        guard (3...30).contains(result.count) else {throw StudioError.stickerCount}
        return result
    }
    static func payload(_ items:[StickerRecord],title:String,store:StudioStore,maximize:Bool = true,whiteOutline:Bool = false,complete:Bool = false,identifier:String = UUID().uuidString,stableTray:Bool = false)throws->Data {
        let artwork=try packArtwork(items,store:store,complete:complete)
        var images:[[String:Any]]=[];var icon:UIImage?
        for (name,source) in artwork {
            let normalized=preparedImage(source,maximize:maximize,whiteOutline:whiteOutline)
            if icon == nil {icon=normalized}
            images.append(stickerEntry(name,data:try webp(normalized)))
        }
        guard let icon else{throw StudioError.invalidImage}
        return try packJSON(images,title:title,icon:stableTray ? (UIImage(named:"StickerBrand") ?? icon) : icon,identifier:identifier)
    }
    static func send(_ items:[StickerRecord],title:String,store:StudioStore,maximize:Bool = true,whiteOutline:Bool = false,complete:Bool = false,identifier:String = UUID().uuidString,stableTray:Bool = false,progress:((Int,Int)->Void)? = nil) async throws {
        let artwork=try packArtwork(items,store:store,complete:complete)
        var images:[[String:Any]]=[];var icon:UIImage?
        for (index,entry) in artwork.enumerated() {
            progress?(index,artwork.count)
            let normalized=preparedImage(entry.1,maximize:maximize,whiteOutline:whiteOutline)
            if icon == nil{icon=normalized}
            guard let cg=normalized.cgImage else{throw StudioError.invalidImage}
            let data=try await Task.detached(priority:.userInitiated){try encodeSticker(cg)}.value
            images.append(stickerEntry(entry.0,data:data))
            progress?(index+1,artwork.count)
        }
        guard let icon else{throw StudioError.invalidImage}
        let data=try packJSON(images,title:title,icon:stableTray ? (UIImage(named:"StickerBrand") ?? icon) : icon,identifier:identifier)
        guard let link=URL(string:"whatsapp://stickerPack")else{throw StudioError.noWhatsApp}
        UIPasteboard.general.setItems([["net.whatsapp.third-party.sticker-pack":data]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(180)])
        guard await UIApplication.shared.open(link)else{throw StudioError.noWhatsApp}
    }
}
