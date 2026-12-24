import SwiftUI
import UIKit
import CoreGraphics
import Foundation

enum PartsMode: String, CaseIterable, Identifiable {
    case words, lines, phrase
    var id: Self {self}
    var title: String {switch self{case .words:return tr("كل كلمة","Each word");case .lines:return tr("كل سطر","Each line");case .phrase:return tr("عبارة واحدة","One phrase")}}
}
enum StickerParts {
    static func components(_ text: String, mode: PartsMode) -> [String] {
        let values: [String]
        switch mode {
        case .words: values = text.split(whereSeparator:{$0.isWhitespace}).map(String.init)
        case .lines: values = text.components(separatedBy:.newlines)
        case .phrase: values = [text]
        }
        return Array(values.map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty}.prefix(24))
    }
    static let colors = [Ink(0x563BD8),Ink(0xF28D24),Ink(0xDB437B),Ink(0x168B82),Ink(0x2C67C9),Ink(0x6D459D)]
    static func layers(_ text: String, mode: PartsMode, style: DesignLayer? = nil, colorful: Bool = true) -> [DesignLayer] {
        let values = components(text,mode:mode)
        let count = values.count
        let columns = count > 7 ? (count > 16 ? 3 : 2) : 1
        let rows = max(1,(count+columns-1)/columns)
        let h = min(0.32,0.86 / Double(rows))
        return values.enumerated().map { i,word in
            let col = i % columns, row = i / columns
            let cellWidth = 0.94 / Double(columns)
            var l = style ?? Design.stickerText(word,color:colors[i % colors.count])
            l.id = UUID(); l.text = word; l.kind = .text; l.image = nil; l.artworkTitle = nil
            l.x = columns == 1 ? 0.5 : 0.97-cellWidth*(Double(col)+0.5)
            l.y = 0.5+(Double(row)-Double(rows-1)/2)*h
            l.width = cellWidth*0.96
            l.scale = 1; l.rotation = 0; l.hidden = false; l.locked = false
            let length = max(1,word.count)
            l.size = min(88, min(512*h*0.62, 512*l.width/(Double(length)*0.63+1.2)))
            if count == 1 {l.size = min(98,512*l.width/(Double(length)*0.63+1.5))}
            if colorful && style == nil {l.badge?.color = colors[i%colors.count]; l.badge?.secondary = colors[i%colors.count]}
            return l
        }
    }
    static func design(_ text: String, mode: PartsMode) -> Design {
        var d = Design.blank(width:512,height:512,sticker:true)
        d.title = String(text.trimmingCharacters(in:.whitespacesAndNewlines).prefix(45))
        d.layers = layers(text,mode:mode)
        return d
    }
    static func emoji(_ text: String) -> DesignLayer {
        var l = DesignLayer()
        l.text = text; l.font = StudioFont.regular; l.size = 96; l.width = 0.45
        l.color = .white; l.shadowRadius = 0; l.x = 0.5; l.y = 0.3
        l.emojiSticker = true; l.outline = .white; l.outlineWidth = 5; l.outerOutline = Ink(0x563BD8); l.outerOutlineWidth = 2
        return l
    }
}
// Editable vector sticker art; no flattened or copied template assets.
enum PopStickerStyle {
    static let colors:[Ink] = [Ink(0x6931C1),Ink(0xE82F7A),Ink(0x078FBA),Ink(0xF2A623),Ink(0x37AD77)]
    static let lights:[Ink] = [Ink(0xBF91FF),Ink(0xFF91C3),Ink(0x64D8F4),Ink(0xFFE174),Ink(0x9AE5AB)]
    static let darks:[Ink] = [Ink(0x432272),Ink(0xA51B52),Ink(0x075F83),Ink(0xAE6414),Ink(0x1D7753)]
    static func style(_ l: inout DesignLayer, index:Int, canvasWidth:Double) {
        let i = index % colors.count, unit = canvasWidth/512
        if l.emojiSticker == true {
            l.outline = .white;l.outlineWidth = 5*unit;l.outerOutline = darks[i];l.outerOutlineWidth = 2*unit
        } else {
            l.color=lights[i];l.secondary=colors[i];l.gradient=true
            l.outline = .white;l.outlineWidth=6*unit;l.outerOutline=darks[i];l.outerOutlineWidth=3*unit
            var b=TextBadge();b.color=lights[(i+3)%colors.count];b.secondary=colors[(i+3)%colors.count]
            b.gradient=true;b.shape = .rounded;b.roundness=0.42;b.horizontal=0.30;b.vertical=0.13
            b.border=Ink.white;b.borderWidth=2*unit;b.stitched=true;l.badge=b
        }
        l.shadow=Ink(0x222044,alpha:0.25);l.shadowRadius=3*unit;l.shadowX=0;l.shadowY=4*unit
        l.gloss=true
    }
    static func decoration(_ kind:ShapeKind,index:Int = 0,x:Double = 0.5,y:Double = 0.27,extent:Double = 0.15,rotation:Double = 0,canvasWidth:Double = 512) -> DesignLayer {
        let i=index % colors.count,unit=canvasWidth/512
        var l=DesignLayer(kind:.shape)
        l.shape=kind;l.x=x;l.y=y;l.width=extent;l.height=extent;l.rotation=rotation
        l.color=lights[i];l.secondary=colors[i];l.gradient=true
        l.outline = darks[i];l.outlineWidth=2.5*unit;l.outerOutline = .white;l.outerOutlineWidth=3*unit
        l.shadow=Ink(0x332244,alpha:0.18);l.shadowRadius=2*unit;l.shadowX=0;l.shadowY=2*unit;l.gloss=true
        return l
    }
    static func surround(_ layer:DesignLayer,design:Design) -> [DesignLayer] {
        let x=layer.x,y=layer.y
        let horizontal=min(0.39,max(0.15,layer.width*layer.scale*0.46))
        let vertical=min(0.31,max(0.12,layer.kind == .text ? layer.size*layer.scale/Double(design.height)*0.85 : layer.height*layer.scale*0.55))
        func clamp(_ n:Double)->Double {min(0.91,max(0.09,n))}
        let specs:[(ShapeKind,Int,Double,Double,Double,Double)] = [
            (.heart,1,x-horizontal,y-vertical,0.11,-20),
            (.sparkle,3,x+horizontal,y-vertical,0.09,12),
            (.flower,4,x-horizontal,y+vertical,0.10,-10),
            (.star,2,x+horizontal,y+vertical,0.10,18),
            (.rays,0,x+horizontal*0.75,y-vertical*1.25,0.07,-12)
        ]
        return specs.map { decoration($0.0,index:$0.1,x:clamp($0.2),y:clamp($0.3),extent:$0.4,rotation:$0.5,canvasWidth:Double(design.width)) }
    }
    static func design(_ title:String,lines:[String],palette:Int = 0) -> Design {
        var d=Design.blank(width:512,height:512,sticker:true);d.title=title
        let spacing=lines.count == 3 ? 0.255 : 0.32
        var layers:[DesignLayer]=[]
        for (i,line) in lines.enumerated() {
            var l=DesignLayer()
            l.text=line;l.font=StudioFont.bold;l.width=0.78;l.lineSpacing=0
            l.size=min(lines.count == 3 ? 77 : 88, 348/(Double(max(2,line.count))*0.62+1.1))
            l.y=0.5+(Double(i)-Double(lines.count-1)/2)*spacing
            l.x=i % 2 == 0 ? 0.48 : 0.53;l.rotation=i % 2 == 0 ? -4 : 4
            style(&l,index:(palette+i)%colors.count,canvasWidth:512)
            layers.append(l)
        }
        let ornaments:[(ShapeKind,Int,Double,Double,Double,Double)] = [
            (.heart,1,0.12,0.14,0.14,-20),(.sparkle,3,0.86,0.12,0.11,10),
            (.flower,1,0.09,0.45,0.12,-12),(.swirl,0,0.89,0.38,0.12,15),
            (.heart,2,0.88,0.68,0.13,18),(.star,3,0.13,0.78,0.11,-15),
            (.rays,4,0.70,0.91,0.09,25),(.circle,1,0.25,0.92,0.035,0)
        ]
        d.layers=layers+ornaments.map{decoration($0.0,index:($0.1+palette)%colors.count,x:$0.2,y:$0.3,extent:$0.4,rotation:$0.5)}
        return d
    }
}
struct CalligraphyAsset: Codable, Identifiable, Equatable {
    var id = UUID()
    let file: String
    let title: String
    let aspect: Double
    func layer() -> DesignLayer {
        var l = DesignLayer.photo(file,aspect:aspect)
        l.artworkTitle = title
        l.width = min(0.88,0.88*aspect);l.height = l.width/max(0.01,aspect)
        l.color = Ink(0x563BD8);l.secondary = .gold
        return l
    }
    func design() -> Design {
        var d = Design.blank(width:512,height:512,sticker:true)
        d.title = title; d.layers = [layer()]
        return d
    }
}
enum CalligraphyProcessing {
    static func read(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {if scoped {url.stopAccessingSecurityScopedResource()}}
        var contents: Data?, problem: NSError?
        NSFileCoordinator(filePresenter:nil).coordinate(readingItemAt:url,options:[],error:&problem) { path in
            contents = try? Data(contentsOf:path)
        }
        if let contents {return contents}
        return try Data(contentsOf:url)
    }
    static func rasterData(_ data: Data) throws -> Data {
        guard data.count < 60_000_000 else {throw StudioError.invalidImage}
        if data.starts(with:Array("%PDF".utf8)) {
            guard let provider = CGDataProvider(data:data as CFData),let pdf = CGPDFDocument(provider),let page = pdf.page(at:1) else {throw StudioError.invalidImage}
            let box = page.getBoxRect(.cropBox)
            guard box.width > 0,box.height > 0 else {throw StudioError.invalidImage}
            let scale = 1800/max(box.width,box.height)
            let size = CGSize(width:max(1,box.width*scale),height:max(1,box.height*scale))
            let format = UIGraphicsImageRendererFormat();format.scale = 1;format.opaque = false
            let image = UIGraphicsImageRenderer(size:size,format:format).image { ctx in
                let cg = ctx.cgContext
                cg.translateBy(x:0,y:size.height);cg.scaleBy(x:1,y:-1)
                cg.concatenate(page.getDrawingTransform(.cropBox,rect:CGRect(origin:.zero,size:size),rotate:0,preserveAspectRatio:true))
                cg.drawPDFPage(page)
            }
            guard let png = image.pngData() else {throw StudioError.invalidImage}
            return png
        }
        return data
    }
    // Remove white or light backgrounds, retaining antialiased edges. Original file stays intact.
    static func removeLightBackground(_ image: UIImage) throws -> Data {
        guard let cg = image.cgImage else {throw StudioError.invalidImage}
        let w = cg.width,h = cg.height
        guard w > 0,h > 0,w*h <= 6_000_000 else {throw StudioError.invalidImage}
        var bytes = [UInt8](repeating:0,count:w*h*4)
        let result: CGImage? = bytes.withUnsafeMutableBytes { ptr in
            guard let context = CGContext(data:ptr.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {return nil}
            context.draw(cg,in:CGRect(x:0,y:0,width:w,height:h))
            guard let raw = ptr.bindMemory(to:UInt8.self).baseAddress else {return nil}
            for i in stride(from:0,to:w*h*4,by:4) {
                let a = Double(raw[i+3])/255
                if a < 0.01 {continue}
                let light = min(Double(raw[i]),Double(raw[i+1]),Double(raw[i+2]))/(255*a)
                let keep = max(0,min(1,(1-light)/0.25))
                for j in 0...3 {raw[i+j] = UInt8(Double(raw[i+j])*keep)}
            }
            return context.makeImage()
        }
        guard let result,let png = UIImage(cgImage:result).pngData() else {throw StudioError.invalidImage}
        return png
    }
}
