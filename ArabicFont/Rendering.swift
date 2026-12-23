import SwiftUI
import UIKit
import CoreGraphics
import libwebp

@MainActor enum ArtworkRenderer {
    static func textAttributes(_ l: DesignLayer, color: UIColor? = nil, stroke: Bool = false) -> [NSAttributedString.Key:Any] {
        let font = UIFont(name:l.font,size:l.size) ?? UIFont.systemFont(ofSize:l.size,weight:.semibold)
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
        let height: Double
        if l.kind == .text {
            let text = NSAttributedString(string:l.text.isEmpty ? " " : l.text,attributes:textAttributes(l))
            let measured = text.boundingRect(with:CGSize(width:width,height:100_000),options:options,context:nil)
            height = max(l.size*1.15,ceil(measured.height)+l.size*0.23+l.outlineWidth*2)
        } else { height = max(3,l.height*Double(d.width)) }
        return CGRect(x:-width/2,y:-height/2,width:width,height:height)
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
                let box = rect.insetBy(dx:0,dy:l.size*0.06)
                let attributed = NSAttributedString(string:l.text,attributes:textAttributes(l,stroke:true))
                if l.gradient {
                    attributed.draw(with:box,options:options,context:nil)
                    // Mask gradient by the glyph alpha, leaving the stroke untouched.
                    let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false
                    let size = box.size
                    if size.width > 0 && size.height > 0 && size.width*size.height < 16_000_000 {
                        let image = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
                            let local = CGRect(origin:.zero,size:size)
                            NSAttributedString(string:l.text,attributes:textAttributes(l,color:.white)).draw(with:local,options:options,context:nil)
                            ctx.cgContext.setBlendMode(.sourceIn)
                            gradient(ctx.cgContext,rect:local,from:l.color,to:l.secondary)
                        }
                        image.draw(in:box)
                    }
                } else { attributed.draw(with:box,options:options,context:nil) }
            case .photo:
                if let image = store.image(l.image) { drawPhoto(image,in:rect,fill:false,cg:cg) }
            case .shape:
                let path: UIBezierPath
                switch l.shape {
                case .circle: path = UIBezierPath(ovalIn:rect)
                case .rounded: path = UIBezierPath(roundedRect:rect,cornerRadius:min(rect.width,rect.height)*0.23)
                case .rectangle: path = UIBezierPath(rect:rect)
                }
                cg.saveGState(); path.addClip()
                if l.gradient { gradient(cg,rect:rect,from:l.color,to:l.secondary) }
                else { l.color.ui.setFill(); path.fill() }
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
    static func sticker(_ d: Design, store: StudioStore) -> UIImage {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image { ctx in
            let s = 472/max(d.size.width,d.size.height)
            ctx.cgContext.translateBy(x:(512-d.size.width*s)/2,y:(512-d.size.height*s)/2)
            ctx.cgContext.scaleBy(x:s,y:s)
            draw(d,in:ctx.cgContext,store:store,transparent:true)
        }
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
    static func webp(_ image: UIImage) throws -> Data {
        guard let cg = image.cgImage else { throw StudioError.invalidImage }
        let w = cg.width, h = cg.height
        var bytes = [UInt8](repeating:0,count:w*h*4)
        let rendered = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data:buffer.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
            ctx.draw(cg,in:CGRect(x:0,y:0,width:w,height:h)); return true
        }
        guard rendered else { throw StudioError.invalidImage }
        for i in stride(from:0,to:bytes.count,by:4) {
            let a = Int(bytes[i+3]); if a > 0 && a < 255 { for c in 0..<3 { bytes[i+c] = UInt8(min(255,Int(bytes[i+c])*255/a)) } }
        }
        for q: Float in [90,75,60,45,30,15] {
            var pointer: UnsafeMutablePointer<UInt8>?
            let count = bytes.withUnsafeBufferPointer { buffer in WebPEncodeRGBA(buffer.baseAddress,Int32(w),Int32(h),Int32(w*4),q,&pointer) }
            if let pointer {
                defer { WebPFree(pointer) }
                if count > 0 && count <= 100_000 { return Data(bytes:pointer,count:count) }
            }
        }
        throw StudioError.stickerSize
    }
    static func send(_ items: [StickerRecord], title: String, store: StudioStore) async throws {
        guard (3...30).contains(items.count) else { throw StudioError.stickerCount }
        guard let link = URL(string:"whatsapp://stickerPack"), UIApplication.shared.canOpenURL(link) else { throw StudioError.noWhatsApp }
        var images: [[String:Any]] = []
        for item in items {
            guard let ui = store.stickerImage(item) else { throw StudioError.invalidImage }
            images.append(["image_data":try webp(ui).base64EncodedString(),"emojis":["✨"],"accessibility_text":String(item.title.prefix(125))])
        }
        guard let first = items.first,let icon = store.stickerImage(first) else { throw StudioError.invalidImage }
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let tray = UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:format).image { _ in icon.draw(in:CGRect(x:0,y:0,width:96,height:96)) }
        guard let png = tray.pngData(), png.count <= 50_000 else { throw StudioError.stickerSize }
        let json: [String:Any] = ["identifier":UUID().uuidString,"name":String(title.prefix(100)),"publisher":"iRaMzi","tray_image":png.base64EncodedString(),"animated_sticker_pack":false,"stickers":images]
        let data = try JSONSerialization.data(withJSONObject:json)
        UIPasteboard.general.setItems([["net.whatsapp.third-party.sticker-pack":data]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(60)])
        guard await UIApplication.shared.open(link) else { throw StudioError.noWhatsApp }
    }
}
