import Foundation
import SwiftUI
import UIKit
import CoreText
import ImageIO
import UniformTypeIdentifiers

enum StudioError: LocalizedError {
    case invalidFont, duplicateFont, invalidImage, invalidExport, stickerCount, stickerSize, noWhatsApp, noGroup
    var errorDescription: String? {
        switch self {
        case .invalidFont: return tr("ملف الخط غير صالح أو غير مدعوم.","Invalid or unsupported font.")
        case .duplicateFont: return tr("هذا الخط موجود بالفعل.","This font is already available.")
        case .invalidImage: return tr("تعذّر قراءة الصورة.","Could not read the image.")
        case .invalidExport: return tr("تعذّر إنشاء الملف.","Could not create the file.")
        case .stickerCount: return tr("تحتاج الحزمة إلى ٣–٣٠ ملصقاً.","A pack needs 3–30 stickers.")
        case .stickerSize: return tr("الملصق أكبر من الحد المسموح. بسّط التصميم.","Sticker exceeds the size limit. Simplify the design.")
        case .noWhatsApp: return tr("لم يُفتح واتساب. تأكد من تثبيته.","WhatsApp could not be opened. Check that it is installed.")
        case .noGroup: return tr("مشاركة ملصقات iMessage تتطلب توقيعاً يدعم App Groups. يمكنك مشاركة PNG.","iMessage sticker sharing requires signing with App Groups. You can share PNG instead.")
        }
    }
}
struct FontFace: Identifiable, Codable, Equatable {
    var id: String { postScript }
    let postScript: String
    let display: String
    let category: String
    let imported: Bool
    let file: String?
    var categoryName: String {
        switch category {
        case "kufi": return tr("كوفي","Kufi")
        case "naskh": return tr("نسخ","Naskh")
        case "sans": return tr("عصري","Modern")
        case "nastaliq": return tr("نستعليق","Nastaliq")
        case "custom": return tr("مستوردة","Imported")
        default: return tr("النظام","System")
        }
    }
}

@MainActor final class FontLibrary: ObservableObject {
    @Published private(set) var faces: [FontFace] = []
    @Published private(set) var favorites: Set<String> = []
    private let folder: URL
    init() {
        folder = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("ArabicFont/Fonts",isDirectory:true)
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        favorites = Set(UserDefaults.standard.stringArray(forKey:"favoriteFonts") ?? [])
        let bundleFonts = Bundle.main.urls(forResourcesWithExtension:"ttf",subdirectory:nil) ?? []
        for url in bundleFonts.sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
            if let f = try? register(url, imported:false) { faces.append(f) }
        }
        for name in ["GeezaPro","GeezaPro-Bold","AlNile","AlNile-Bold","Damascus","DamascusBold","DiwanMishafi","KohinoorArabic-Regular","KohinoorArabic-Bold","Baghdad","Farah","Beirut","AlBayan","AlBayan-Bold"] {
            if let font = UIFont(name:name,size:20), !faces.contains(where:{$0.postScript == name}) {
                faces.append(FontFace(postScript:name,display:font.fontName,category:"system",imported:false,file:nil))
            }
        }
        if let urls = try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil) {
            for url in urls.sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
                if let f = try? register(url, imported:true), !faces.contains(where:{$0.id == f.id}) { faces.append(f) }
            }
        }
    }
    private func register(_ url: URL, imported: Bool) throws -> FontFace {
        guard let provider = CGDataProvider(url:url as CFURL), let cg = CGFont(provider),
              let nameRef = cg.postScriptName else { throw StudioError.invalidFont }
        let name = nameRef as String
        if UIFont(name:name,size:18) == nil {
            var error: Unmanaged<CFError>?
            guard CTFontManagerRegisterFontsForURL(url as CFURL,.process,&error) else {
                if let e = error?.takeRetainedValue() { NSLog("Font registration: %@", String(describing:e)) }; throw StudioError.invalidFont
            }
        }
        guard let font = UIFont(name:name,size:18) else { throw StudioError.invalidFont }
        let lower = name.lowercased()
        let category = imported ? "custom" : lower.contains("kufi") ? "kufi" : lower.contains("naskh") ? "naskh" : lower.contains("nastaliq") ? "nastaliq" : "sans"
        return FontFace(postScript:name,display:font.fontName.replacingOccurrences(of:"-",with:" "),category:category,imported:imported,file:imported ? url.lastPathComponent : nil)
    }
    @discardableResult func importFont(_ source: URL) throws -> FontFace {
        let accessed = source.startAccessingSecurityScopedResource()
        defer { if accessed { source.stopAccessingSecurityScopedResource() } }
        let ext = source.pathExtension.lowercased()
        guard ["ttf","otf"].contains(ext), let provider = CGDataProvider(url:source as CFURL),
              let cg = CGFont(provider), let ps = cg.postScriptName else { throw StudioError.invalidFont }
        guard !faces.contains(where:{$0.id == ps as String}) else { throw StudioError.duplicateFont }
        let destination = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
        try FileManager.default.copyItem(at:source,to:destination)
        do {
            let face = try register(destination,imported:true); faces.append(face); return face
        } catch { try? FileManager.default.removeItem(at:destination); throw error }
    }
    func toggle(_ face: FontFace) {
        if favorites.contains(face.id) { favorites.remove(face.id) } else { favorites.insert(face.id) }
        UserDefaults.standard.set(Array(favorites),forKey:"favoriteFonts")
    }
}

struct StickerRecord: Identifiable, Codable, Equatable {
    var id = UUID()
    let file: String
    var title: String
}

@MainActor final class StudioStore: ObservableObject {
    @Published private(set) var projects: [Design] = []
    @Published private(set) var stickers: [StickerRecord] = []
    @Published var error: String? = nil
    let root: URL
    private let cache = NSCache<NSString,UIImage>()
    static let appGroup = "group.com.iramzi.arabicfont"
    init(root customRoot: URL? = nil) {
        root = customRoot ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("ArabicFont",isDirectory:true)
        for url in [root,assets,projectDir,stickerDir] { do { try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true) } catch { self.error = error.localizedDescription } }
        if let files = try? FileManager.default.contentsOfDirectory(at:projectDir,includingPropertiesForKeys:nil) {
            projects = files.filter{$0.pathExtension == "json"}.compactMap { url in
                guard let data = try? Data(contentsOf:url) else { return nil }
                return try? JSONDecoder().decode(Design.self,from:data)
            }.sorted{$0.updated > $1.updated}
        }
        if let data = try? Data(contentsOf:root.appendingPathComponent("stickers.json")) {
            stickers = (try? JSONDecoder().decode([StickerRecord].self,from:data)) ?? []
        }
        cache.totalCostLimit = 72 * 1024 * 1024
    }
    var assets: URL { root.appendingPathComponent("Assets",isDirectory:true) }
    var projectDir: URL { root.appendingPathComponent("Projects",isDirectory:true) }
    var stickerDir: URL { root.appendingPathComponent("Stickers",isDirectory:true) }
    func save(_ d: Design) {
        var design = d; design.updated = Date()
        do {
            try JSONEncoder().encode(design).write(to:projectDir.appendingPathComponent(design.id.uuidString+".json"),options:.atomic)
            projects.removeAll{$0.id == design.id}; projects.insert(design,at:0)
        } catch { self.error = error.localizedDescription }
    }
    func delete(_ design: Design) {
        do {
            try FileManager.default.removeItem(at:projectDir.appendingPathComponent(design.id.uuidString+".json"))
            projects.removeAll{$0.id == design.id}
        } catch { self.error = error.localizedDescription }
    }
    func duplicate(_ design: Design) -> Design {
        var copy = design; copy.id = UUID(); copy.title += tr(" — نسخة"," — Copy"); save(copy); return copy
    }
    func importImage(_ data: Data) throws -> (String, Double) {
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:2400] as CFDictionary) else { throw StudioError.invalidImage }
        let ui = UIImage(cgImage:image)
        guard let png = ui.pngData() else { throw StudioError.invalidImage }
        let name = UUID().uuidString+".png"
        try png.write(to:assets.appendingPathComponent(name),options:.atomic)
        cache.setObject(ui,forKey:name as NSString,cost:image.width*image.height*4)
        return (name,Double(image.width)/Double(image.height))
    }
    func image(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        if let cached = cache.object(forKey:name as NSString) { return cached }
        guard let ui = UIImage(contentsOfFile:assets.appendingPathComponent(name).path) else { return nil }
        cache.setObject(ui,forKey:name as NSString,cost:Int(ui.size.width*ui.size.height*4)); return ui
    }
    func addSticker(_ image: UIImage, title: String) throws {
        guard let data = image.pngData() else { throw StudioError.invalidExport }
        let file = UUID().uuidString+".png"
        try data.write(to:stickerDir.appendingPathComponent(file),options:.atomic)
        let record = StickerRecord(file:file,title:title)
        let list = [record]+stickers
        try JSONEncoder().encode(list).write(to:root.appendingPathComponent("stickers.json"),options:.atomic)
        stickers = list
        if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:Self.appGroup) {
            let folder = group.appendingPathComponent("Stickers",isDirectory:true)
            try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try? data.write(to:folder.appendingPathComponent(file),options:.atomic)
        }
    }
    func removeSticker(_ s: StickerRecord) {
        let list = stickers.filter{$0.id != s.id}
        do {
            try JSONEncoder().encode(list).write(to:root.appendingPathComponent("stickers.json"),options:.atomic)
            stickers = list
            try? FileManager.default.removeItem(at:stickerDir.appendingPathComponent(s.file))
            if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:Self.appGroup) {
                try? FileManager.default.removeItem(at:group.appendingPathComponent("Stickers").appendingPathComponent(s.file))
            }
        } catch { self.error = error.localizedDescription }
    }
    func stickerImage(_ s: StickerRecord) -> UIImage? { UIImage(contentsOfFile:stickerDir.appendingPathComponent(s.file).path) }
}
