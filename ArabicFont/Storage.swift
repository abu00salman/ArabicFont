import ZIPFoundation
import Foundation
import SwiftUI
import UIKit
import CoreText
import ImageIO
import CoreGraphics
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
        case .stickerSize: return tr("تعذّر ضغط الملصق إلى حد واتساب. جرّب مشاركة PNG أو تعديل الصورة.","Could not compress this sticker to the WhatsApp limit. Share PNG or adjust the artwork.")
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

enum StudioFont {
    static let regular = "apple-system-regular"
    static let medium = "apple-system-medium"
    static let bold = "apple-system-bold"
    static let heavy = "apple-system-heavy"
    static func ui(_ name: String, size: CGFloat) -> UIFont {
        switch name {
        case regular: return .systemFont(ofSize:size,weight:.regular)
        case medium: return .systemFont(ofSize:size,weight:.medium)
        case bold: return .systemFont(ofSize:size,weight:.bold)
        case heavy: return .systemFont(ofSize:size,weight:.heavy)
        default: return UIFont(name:name,size:size) ?? .systemFont(ofSize:size,weight:.regular)
        }
    }
    static func preview(_ name: String, size: CGFloat) -> Font {
        switch name {
        case regular: return .system(size:size,weight:.regular)
        case medium: return .system(size:size,weight:.medium)
        case bold: return .system(size:size,weight:.bold)
        case heavy: return .system(size:size,weight:.heavy)
        default: return .custom(name,size:size)
        }
    }
}
@MainActor final class FontLibrary: ObservableObject {
    @Published private(set) var faces: [FontFace] = []
    @Published private(set) var favorites: Set<String> = []
    private let folder: URL
    init(folder customFolder: URL? = nil, includeBundled: Bool = true, includeSystem: Bool = true) {
        folder = customFolder ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("StickerPro/Fonts",isDirectory:true)
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        favorites = Set(UserDefaults.standard.stringArray(forKey:"favoriteFonts") ?? [])
        faces = [
            FontFace(postScript:StudioFont.regular,display:tr("خط الآيفون • عادي","iPhone System • Regular"),category:"system",imported:false,file:nil),
            FontFace(postScript:StudioFont.medium,display:tr("خط الآيفون • متوسط","iPhone System • Medium"),category:"system",imported:false,file:nil),
            FontFace(postScript:StudioFont.bold,display:tr("خط الآيفون • عريض","iPhone System • Bold"),category:"system",imported:false,file:nil),
            FontFace(postScript:StudioFont.heavy,display:tr("خط الآيفون • ثقيل","iPhone System • Heavy"),category:"system",imported:false,file:nil)
        ]
        if includeBundled {
            let bundleFonts = (Bundle.main.urls(forResourcesWithExtension:"ttf",subdirectory:nil) ?? []) + (Bundle.main.urls(forResourcesWithExtension:"otf",subdirectory:nil) ?? [])
            for url in bundleFonts.sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
                append((try? register(url, imported:false)) ?? [])
            }
        }
        if let urls = try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil) {
            for url in urls.sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
                let imported = (try? register(url, imported:true)) ?? []
                append(imported)
            }
        }
        if includeSystem {
            for name in UIFont.familyNames.sorted().flatMap({UIFont.fontNames(forFamilyName:$0)}) {
                guard let font = UIFont(name:name,size:20), Self.supportsArabic(name), !faces.contains(where:{$0.id == name}) else { continue }
                faces.append(FontFace(postScript:name,display:font.fontName,category:"system",imported:false,file:nil))
            }
        }
    }
    private func append(_ newFaces: [FontFace]) {
        for face in newFaces where !faces.contains(where:{$0.id == face.id}) { faces.append(face) }
    }
    private static func supportsArabic(_ name: String) -> Bool {
        let font = CTFontCreateWithName(name as CFString,20,nil)
        let chars = Array("ابتع".utf16)
        var glyphs = [CGGlyph](repeating:0,count:chars.count)
        return CTFontGetGlyphsForCharacters(font,chars,&glyphs,chars.count) && glyphs.allSatisfy{$0 != 0}
    }
    private func register(_ url: URL, imported: Bool) throws -> [FontFace] {
        // Identify fonts from their locally copied bytes, not the source provider URL.
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
        var names = descriptors.compactMap { CTFontDescriptorCopyAttribute($0,kCTFontNameAttribute) as? String }
        let data = try Data(contentsOf:url)
        let graphicFont = CGDataProvider(data:data as CFData).flatMap { CGFont($0) }
        if let ref = graphicFont?.postScriptName { let name = ref as String; if !names.contains(name) { names.append(name) } }
        guard !names.isEmpty else { throw StudioError.invalidFont }
        if names.contains(where:{UIFont(name:$0,size:18) == nil}) {
            var error: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL,.process,&error)
            if let failure = error?.takeRetainedValue() { NSLog("Font URL registration: %@", String(describing:failure)) }
            if let graphicFont, let ref = graphicFont.postScriptName, UIFont(name:ref as String,size:18) == nil {
                var graphicsError: Unmanaged<CFError>?
                _ = CTFontManagerRegisterGraphicsFont(graphicFont,&graphicsError)
                if let failure = graphicsError?.takeRetainedValue() { NSLog("Font graphics registration: %@", String(describing:failure)) }
            }
        }
        let result = names.compactMap { name -> FontFace? in
            guard let font = UIFont(name:name,size:18) else { return nil }
            let lower = name.lowercased()
            let category = imported ? "custom" : lower.contains("kufi") ? "kufi" : lower.contains("naskh") ? "naskh" : lower.contains("nastaliq") ? "nastaliq" : "sans"
            return FontFace(postScript:name,display:font.fontName.replacingOccurrences(of:"-",with:" "),category:category,imported:imported,file:imported ? url.lastPathComponent : nil)
        }
        guard !result.isEmpty else { throw StudioError.invalidFont }
        return result
    }
    @discardableResult func importFonts(_ source: URL) throws -> [FontFace] {
        let access = source.startAccessingSecurityScopedResource(); defer { if access { source.stopAccessingSecurityScopedResource() } }
        // A document picker or share sheet can hand off a File Provider URL. Coordinate its
        // read and immediately persist an independent local copy before registering it.
        var coordinatedError: NSError?
        var contents: Data?
        var readError: Error?
        NSFileCoordinator(filePresenter:nil).coordinate(readingItemAt:source,options:[],error:&coordinatedError) { url in
            do { contents = try Data(contentsOf:url) } catch { readError = error }
        }
        let data: Data
        if let contents { data = contents }
        else {
            do { data = try Data(contentsOf:source) }
            catch { if let readError { throw readError }; if let coordinatedError { throw coordinatedError }; throw error }
        }
        if source.pathExtension.lowercased() == "zip" || data.starts(with: [0x50,0x4b,3,4]) {
            return try importArchive(data)
        }
        return try importData(data, filename:source.lastPathComponent)
    }

    private func importArchive(_ data: Data) throws -> [FontFace] {
        guard data.count <= 80_000_000 else { throw FontArchiveError.limit }
        let archive: Archive
        do { archive = try Archive(data: data, accessMode: .read) }
        catch { throw FontArchiveError.unreadable }
        var result: [FontFace] = []
        var seen = Set<String>()
        var budget = 100_000_000
        var candidates = 0
        var failure: Error?
        for (index, entry) in archive.enumerated() {
            guard index < 4096 else { failure = FontArchiveError.limit; break }
            guard entry.type == .file else { continue }
            let parts = entry.path.split(separator: "/")
            guard let leaf = parts.last, !parts.contains("__MACOSX"), !leaf.hasPrefix("."),
                  ["ttf","otf","ttc"].contains((String(leaf) as NSString).pathExtension.lowercased()) else { continue }
            candidates += 1
            guard candidates <= 256 else { failure = FontArchiveError.limit; break }
            guard entry.uncompressedSize <= min(budget, 40_000_000) else {
                failure = FontArchiveError.limit
                continue
            }
            do {
                var bytes = Data()
                let crc = try archive.extract(entry) { chunk in
                    guard chunk.count <= budget, bytes.count + chunk.count <= entry.uncompressedSize else {
                        throw FontArchiveError.limit
                    }
                    budget -= chunk.count
                    bytes.append(chunk)
                }
                guard crc == entry.checksum, bytes.count == entry.uncompressedSize else {
                    throw FontArchiveError.unreadable
                }
                // Never write archive paths to disk. Reuse validation and duplicate handling.
                let imported = try importData(bytes, filename: "archive-font")
                result += imported.filter { seen.insert($0.postScript).inserted }
            } catch { failure = error }
        }
        if result.isEmpty { throw failure ?? FontArchiveError.empty }
        return result
    }
    @discardableResult func importFont(_ source: URL) throws -> FontFace {
        guard let face = try importFonts(source).first else { throw StudioError.invalidFont }; return face
    }
    @discardableResult func importData(_ data: Data, filename: String) throws -> [FontFace] {
        guard data.count >= 12 && data.count <= 40_000_000 else { throw StudioError.invalidFont }
        let signature = Array(data.prefix(4))
        let ext: String
        switch signature {
        case [0,1,0,0], Array("true".utf8): ext = "ttf"
        case Array("OTTO".utf8): ext = "otf"
        case Array("ttcf".utf8): ext = "ttc"
        default: throw StudioError.invalidFont
        }
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let destination = folder.appendingPathComponent(UUID().uuidString + "-" + URL(fileURLWithPath:filename).deletingPathExtension().lastPathComponent).appendingPathExtension(ext)
        try data.write(to:destination,options:.atomic)
        do {
            let registered = try register(destination,imported:true)
            let new = registered.filter { face in !faces.contains(where:{$0.id == face.id}) }
            if new.isEmpty {
                try? FileManager.default.removeItem(at:destination)
                return registered.compactMap { face in faces.first(where:{$0.id == face.id}) }
            }
            // Keep faces for all members including variable and collection fonts.
            append(new)
            return new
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
    var designID: UUID? = nil
    var favorite: Bool? = nil
}

// A stable local identity, name and ordered sticker IDs survive app updates.
struct WhatsAppPackState: Codable, Equatable {
    var identifier = "iramzi-" + UUID().uuidString
    var title = "iRaMzi Stickers"
    var members: [UUID] = []
    var openedWhatsApp = false
    static func load(from root:URL) -> Self {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("whatsapp-pack.json")),
              let pack=try? JSONDecoder().decode(Self.self,from:data) else {return Self()}
        return pack
    }
    func save(to root:URL) throws {
        try JSONEncoder().encode(self).write(to:root.appendingPathComponent("whatsapp-pack.json"),options:.atomic)
    }
    mutating func merge(_ ids:[UUID], available:Set<UUID>) throws {
        var next=members.filter{available.contains($0)}
        for id in ids where available.contains(id) && !next.contains(id) {next.append(id)}
        guard next.count <= 30 else {throw StudioError.stickerCount}
        members=next
    }
}
@MainActor final class StudioStore: ObservableObject {
    @Published private(set) var projects: [Design] = []
    @Published private(set) var stickers: [StickerRecord] = []
    @Published private(set) var calligraphy: [CalligraphyAsset] = []
    @Published var error: String? = nil
    let root: URL
    private let cache = NSCache<NSString,UIImage>()
    static let appGroup = "group.com.iramzi.stickerpro"
    init(root customRoot: URL? = nil) {
        root = customRoot ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("StickerPro",isDirectory:true)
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
        if let data = try? Data(contentsOf:root.appendingPathComponent("calligraphy.json")) {
            calligraphy = (try? JSONDecoder().decode([CalligraphyAsset].self,from:data)) ?? []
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
    func importCalligraphy(_ data: Data, title: String) throws -> CalligraphyAsset {
        let input = try CalligraphyProcessing.rasterData(data)
        let (file,aspect) = try importImage(input)
        let asset = CalligraphyAsset(file:file,title:title.isEmpty ? tr("مخطوطة مستوردة","Imported artwork") : title,aspect:aspect)
        let next = [asset] + calligraphy
        try JSONEncoder().encode(next).write(to:root.appendingPathComponent("calligraphy.json"),options:.atomic)
        calligraphy = next
        return asset
    }
    func removeCalligraphy(_ item: CalligraphyAsset) {
        let next = calligraphy.filter{$0.id != item.id}
        do {
            try JSONEncoder().encode(next).write(to:root.appendingPathComponent("calligraphy.json"),options:.atomic)
            calligraphy = next
        } catch { self.error = error.localizedDescription }
    }
    func image(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        if let cached = cache.object(forKey:name as NSString) { return cached }
        guard let ui = UIImage(contentsOfFile:assets.appendingPathComponent(name).path) else { return nil }
        cache.setObject(ui,forKey:name as NSString,cost:Int(ui.size.width*ui.size.height*4)); return ui
    }
    @discardableResult func addSticker(_ image: UIImage, title: String, designID: UUID? = nil, replacing recordID: UUID? = nil) throws -> StickerRecord {
        guard let data = image.pngData() else { throw StudioError.invalidExport }
        let existing = stickers.first{$0.id == recordID}
        let file = existing?.file ?? UUID().uuidString+".png"
        try data.write(to:stickerDir.appendingPathComponent(file),options:.atomic)
        let record = StickerRecord(id:existing?.id ?? UUID(),file:file,title:title,designID:designID,favorite:existing?.favorite)
        let list = [record]+stickers.filter{$0.id != record.id}
        try JSONEncoder().encode(list).write(to:root.appendingPathComponent("stickers.json"),options:.atomic)
        stickers = list
        if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:Self.appGroup) {
            let folder = group.appendingPathComponent("Stickers",isDirectory:true)
            try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            // iMessage imposes a 500 KB asset limit. Keep the original 512px PNG in our library.
            let groupData = ArtworkRenderer.messagesPNG(image) ?? data
            try? groupData.write(to:folder.appendingPathComponent(file),options:.atomic)
        }
        return record
    }
    func editableSticker(_ sticker: StickerRecord) throws -> Design {
        if let id = sticker.designID, let design = projects.first(where:{$0.id == id}) { return design }
        guard let ui = stickerImage(sticker), let data = ui.pngData() else { throw StudioError.invalidImage }
        let (asset, _) = try importImage(data)
        var design = Design.blank(width:512,height:512,sticker:true)
        design.title = sticker.title
        var layer = DesignLayer.photo(asset,aspect:1); layer.width = 1; layer.height = 1
        design.layers = [layer]
        save(design)
        var list = stickers
        if let index = list.firstIndex(where:{$0.id == sticker.id}) {
            list[index].designID = design.id
            try JSONEncoder().encode(list).write(to:root.appendingPathComponent("stickers.json"),options:.atomic)
            stickers = list
        }
        return design
    }
    func toggleStickerFavorite(_ sticker: StickerRecord) {
        var list = stickers
        guard let index = list.firstIndex(where:{$0.id == sticker.id}) else { return }
        list[index].favorite = !(list[index].favorite ?? false)
        do { try JSONEncoder().encode(list).write(to:root.appendingPathComponent("stickers.json"),options:.atomic); stickers = list } catch {self.error = error.localizedDescription}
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

private enum FontArchiveError: LocalizedError {
    case limit, unreadable, empty
    var errorDescription: String? {
        switch self {
        case .limit: return tr("حزمة الخطوط كبيرة جدًا. جرّب تقسيمها.", "Font archive too large. Try splitting it.")
        case .unreadable: return tr("تعذر فتح ملف ZIP. تحقق من سلامته ومن عدم تشفيره.", "Check that the ZIP is valid and unencrypted.")
        case .empty: return tr("لم نجد خطوط TTF أو OTF أو TTC داخل ملف ZIP.", "No TTF, OTF or TTC fonts found in the ZIP.")
        }
    }
}
