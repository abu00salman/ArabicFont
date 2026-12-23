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
        return l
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
