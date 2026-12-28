import ZIPFoundation
import XCTest
import UIKit
import CoreText
@testable import ArabicFont

final class StudioTests:XCTestCase {
    @MainActor func testZIPFontImport() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root, withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let source = try XCTUnwrap(Bundle.main.url(forResource:"NotoKufiArabic-Regular", withExtension:"ttf"))
        let zip = root.appendingPathComponent("fonts.ZIP")
        let folder = root.appendingPathComponent("Fonts")
        let library = FontLibrary(folder:folder, includeBundled:false, includeSystem:false)
        let invalid = root.appendingPathComponent("invalid.txt")
        try Data("not a font".utf8).write(to:invalid)
        do {
            let archive = try Archive(url:zip, accessMode:.create)
            try archive.addEntry(with:"license.txt", fileURL:invalid)
            try archive.addEntry(with:"bad.otf", fileURL:invalid)
            try archive.addEntry(with:"خطوط/Kufi.TTF", fileURL:source, compressionMethod:.deflate)
            try archive.addEntry(with:"copy.ttf", fileURL:source)
        }
        let imported = try library.importFonts(zip)
        XCTAssertEqual(imported.map(\.id), ["NotoKufiArabic-Regular"])
        XCTAssertEqual(try library.importFonts(zip).count, 1)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath:folder.path).count, 1)
        try Data("broken".utf8).write(to:zip)
        XCTAssertThrowsError(try library.importFonts(zip))
    }

    @MainActor func testProjectPersistenceAndUndo() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store = StudioStore(root:temp)
        let d = Design.blank()
        let editor = EditorSession(d,store:store)
        editor.layer{$0.text = "العَرَبِيَّة"}
        editor.flush()
        XCTAssertEqual(StudioStore(root:temp).projects.first?.layers.first?.text,"العَرَبِيَّة")
        editor.undo();XCTAssertEqual(editor.design.layers.first?.text,d.layers.first?.text)
        editor.redo();XCTAssertEqual(editor.design.layers.first?.text,"العَرَبِيَّة")
        editor.add(DesignLayer(kind:.shape));XCTAssertEqual(editor.design.layers.count,2)
        editor.remove();XCTAssertEqual(editor.design.layers.count,1)
    }
    @MainActor func testFontResourcesAndExports() throws {
        let fonts = FontLibrary()
        XCTAssertNotNil(fonts.faces.first{$0.id == "NotoKufiArabic-Bold"})
        XCTAssertNotNil(UIFont(name:"NotoNaskhArabic-Bold",size:22))
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store = StudioStore(root:temp)
        var d = Design.blank(width:512,height:512,sticker:true)
        d.layers[0].text = "العربية"
        d.layers[0].gradient = true
        let image = ArtworkRenderer.image(d,store:store,transparent:true)
        XCTAssertEqual(image.cgImage?.width,512)
        XCTAssertEqual(image.cgImage?.height,512)
        let png = try ArtworkRenderer.export(.png,design:d,store:store,scale:1,transparent:true)
        XCTAssertTrue(try Data(contentsOf:png).starts(with:[137,80,78,71]))
        let jpg = try ArtworkRenderer.export(.jpeg,design:d,store:store,scale:1,transparent:false)
        XCTAssertTrue(try Data(contentsOf:jpg).starts(with:[255,216]))
        let pdf = try ArtworkRenderer.export(.pdf,design:d,store:store,scale:1,transparent:false)
        XCTAssertTrue(try Data(contentsOf:pdf).starts(with:Array("%PDF".utf8)))
        let sticker = ArtworkRenderer.sticker(d,store:store)
        let webp = try StickerTransfer.webp(sticker)
        XCTAssertTrue(webp.starts(with:Array("RIFF".utf8)))
        XCTAssertLessThanOrEqual(webp.count,100_000)
        try store.addSticker(sticker,title:"ملصق")
        XCTAssertEqual(store.stickers.count,1)
        store.removeSticker(try XCTUnwrap(store.stickers.first))
        XCTAssertTrue(store.stickers.isEmpty)
    }
    @MainActor func testTemplateAndLayerHitTesting() {
        let d = DesignTemplate.all().first!.instantiate()
        XCTAssertNotEqual(d.id,DesignTemplate.all().first!.design.id)
        XCTAssertEqual(ArtworkRenderer.hit(CGPoint(x:540,y:464),in:d),d.layers.first?.id)
    }
    @MainActor func testImportFontCopiesAndPersists() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let source = temp.appendingPathComponent("incoming.ttf")
        let target = temp.appendingPathComponent("Fonts")
        try FileManager.default.createDirectory(at:temp,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:temp)}
        let bundled = try XCTUnwrap(Bundle.main.url(forResource:"NotoKufiArabic-Regular",withExtension:"ttf"))
        try FileManager.default.copyItem(at:bundled,to:source)
        let library = FontLibrary(folder:target,includeBundled:false,includeSystem:false)
        let face = try library.importFont(source)
        XCTAssertTrue(face.imported)
        XCTAssertEqual(face.id,"NotoKufiArabic-Regular")
        XCTAssertTrue(FileManager.default.fileExists(atPath:target.appendingPathComponent(try XCTUnwrap(face.file)).path))
        try FileManager.default.removeItem(at:source)
        let reopened = FontLibrary(folder:target,includeBundled:false,includeSystem:false)
        XCTAssertEqual(reopened.faces.first(where:{$0.id == face.id})?.imported,true)
        XCTAssertTrue(reopened.faces.contains(where:{$0.id == StudioFont.bold}))
        XCTAssertThrowsError(try reopened.importData(Data("not a font".utf8),filename:"fake.otf"))
    }
    @MainActor func testBadgeStackAndStickerPayload() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store = StudioStore(root:temp)
        let design = Design.dhikrStack()
        XCTAssertEqual(design.layers.count,4)
        XCTAssertTrue(design.layers.allSatisfy{$0.badge != nil})
        XCTAssertEqual(design.layers.first?.font,StudioFont.bold)
        let sticker = ArtworkRenderer.sticker(design,store:store,fill:0.94)
        let cg = try XCTUnwrap(sticker.cgImage)
        XCTAssertEqual(cg.width,512);XCTAssertEqual(cg.height,512)
        let bounds = try XCTUnwrap(ArtworkRenderer.alphaBounds(cg))
        XCTAssertGreaterThan(max(bounds.width,bounds.height),420)
        XCTAssertLessThan(max(bounds.width,bounds.height),510)
        XCTAssertTrue(bounds.minX >= 0 && bounds.minY >= 0)
        store.save(design)
        let record = try store.addSticker(sticker,title:design.title,designID:design.id)
        let restored = try store.editableSticker(record)
        XCTAssertEqual(restored.layers.count,4)
        let revised = try store.addSticker(sticker,title:"revised",designID:design.id,replacing:record.id)
        XCTAssertEqual(record.id,revised.id)
        XCTAssertEqual(store.stickers.count,1)
        for d in Design.dhikrSingles().prefix(2) {
            store.save(d)
            try store.addSticker(ArtworkRenderer.sticker(d,store:store),title:d.title,designID:d.id)
        }
        let data = try StickerTransfer.payload(store.stickers,title:"iRaMzi",store:store)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        let images = try XCTUnwrap(json["stickers"] as? [[String:Any]])
        XCTAssertEqual(images.count,3)
        for item in images {
            let webp = try XCTUnwrap(Data(base64Encoded:try XCTUnwrap(item["image_data"] as? String)))
            XCTAssertTrue(webp.starts(with:Array("RIFF".utf8))); XCTAssertLessThanOrEqual(webp.count,100_000)
        }
        XCTAssertThrowsError(try StickerTransfer.payload([record],title:"single",store:store))
    }
    @MainActor func testAutomaticPackCompletionDoesNotSaveExtraStickers() throws {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store=StudioStore(root:temp)
        let designs=Design.dhikrSingles()
        let original=try store.addSticker(ArtworkRenderer.sticker(designs[0],store:store),title:designs[0].title)
        let data=try StickerTransfer.payload([original],title:"One",store:store,complete:true)
        let json=try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        let entries=try XCTUnwrap(json["stickers"] as? [[String:Any]])
        XCTAssertEqual(entries.count,3)
        let titles=entries.compactMap{$0["accessibility_text"] as? String}
        XCTAssertEqual(titles.first,original.title)
        XCTAssertEqual(Set(titles).count,3)
        XCTAssertEqual(store.stickers.count,1)
        XCTAssertTrue(store.projects.isEmpty)
        for entry in entries {
            let image=try XCTUnwrap(Data(base64Encoded:try XCTUnwrap(entry["image_data"] as? String)))
            XCTAssertLessThanOrEqual(image.count,99_500)
        }
        let second=try store.addSticker(ArtworkRenderer.sticker(designs[1],store:store),title:designs[1].title)
        XCTAssertEqual(try StickerTransfer.packArtwork([original,second],store:store,complete:true).count,3)
        XCTAssertEqual(store.stickers.count,2)
        XCTAssertThrowsError(try StickerTransfer.packArtwork([],store:store,complete:true))
    }
    @MainActor func testPersistentPackMergeAndStableIdentity() throws {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store=StudioStore(root:temp)
        let designs=Design.dhikrSingles()
        let records=try designs.map{try store.addSticker(ArtworkRenderer.sticker($0,store:store),title:$0.title)}
        var pack=WhatsAppPackState()
        let id=pack.identifier
        let available=Set(records.map(\.id))
        try pack.merge(Array(records.prefix(3)).map(\.id),available:available)
        try pack.save(to:temp)
        pack=WhatsAppPackState.load(from:temp)
        try pack.merge([records[3].id,records[0].id],available:available)
        XCTAssertEqual(pack.identifier,id)
        XCTAssertEqual(pack.members,records.map(\.id))
        let first=try StickerTransfer.payload(Array(records.prefix(3)),title:pack.title,store:store,identifier:id,stableTray:true)
        let second=try StickerTransfer.payload(records,title:pack.title,store:store,identifier:id,stableTray:true)
        let a=try XCTUnwrap(JSONSerialization.jsonObject(with:first) as? [String:Any])
        let b=try XCTUnwrap(JSONSerialization.jsonObject(with:second) as? [String:Any])
        XCTAssertEqual(a["identifier"] as? String,b["identifier"] as? String)
        XCTAssertEqual(a["tray_image"] as? String,b["tray_image"] as? String)
        XCTAssertEqual((b["stickers"] as? [[String:Any]])?.count,4)
    }
    @MainActor func testColorPopTemplatesAndEditableDecorationExport() throws {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store=StudioStore(root:temp)
        let templates=StickerTemplate.catalog().filter{$0.category=="pop"}
        XCTAssertEqual(templates.count,8)
        let template=try XCTUnwrap(templates.first)
        let design=template.instantiate()
        XCTAssertTrue(design.transparent)
        XCTAssertEqual(design.layers.filter{$0.kind == .text}.count,3)
        XCTAssertEqual(design.layers.filter{$0.kind == .shape}.count,8)
        XCTAssertTrue(design.layers.filter{$0.kind == .text}.allSatisfy{$0.badge?.stitched == true && ($0.outerOutlineWidth ?? 0)>0})
        let decoded=try JSONDecoder().decode(Design.self,from:JSONEncoder().encode(design))
        XCTAssertEqual(decoded,design)
        let session=EditorSession(decoded,store:store)
        session.selection=design.layers[0].id
        let around=PopStickerStyle.surround(design.layers[0],design:design)
        session.addParts(around)
        XCTAssertEqual(session.design.layers.count,design.layers.count+5)
        session.undo()
        XCTAssertEqual(session.design.layers.count,design.layers.count)
        let image=ArtworkRenderer.sticker(design,store:store)
        let cg=try XCTUnwrap(image.cgImage)
        XCTAssertEqual(cg.width,512);XCTAssertEqual(cg.height,512)
        XCTAssertNotNil(ArtworkRenderer.alphaBounds(cg))
        XCTAssertLessThanOrEqual(try StickerTransfer.webp(image).count,99_500)
        var emoji=Design.blank(width:512,height:512,sticker:true)
        emoji.layers=[StickerParts.emoji("❤️")]
        let outlined=try XCTUnwrap(ArtworkRenderer.image(emoji,store:store).cgImage)
        let bounds=try XCTUnwrap(ArtworkRenderer.alphaBounds(outlined))
        emoji.layers[0].emojiSticker=false;emoji.layers[0].outlineWidth=0;emoji.layers[0].outerOutlineWidth=0
        let plain=try XCTUnwrap(ArtworkRenderer.image(emoji,store:store).cgImage)
        XCTAssertGreaterThanOrEqual(bounds.width,try XCTUnwrap(ArtworkRenderer.alphaBounds(plain)).width)
    }
    @MainActor func testLegacyDesignDecoding() throws {
        var d = Design.blank();d.layers[0].badge = nil
        let original = try JSONEncoder().encode(d)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with:original) as? [String:Any])
        let decoded = try JSONDecoder().decode(Design.self,from:JSONSerialization.data(withJSONObject:obj))
        XCTAssertNil(decoded.layers.first?.badge)
        XCTAssertEqual(decoded.layers.count,1)
    }

    @MainActor func testIndependentWordsEmojiAndCatalog() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let store = StudioStore(root:temp)
        let d = StickerParts.design("صباح الخير",mode:.words)
        XCTAssertEqual(d.layers.map(\.text),["صباح","الخير"])
        XCTAssertNotEqual(d.layers[0].id,d.layers[1].id)
        let session = EditorSession(d,store:store)
        session.selection=d.layers[0].id
        session.layer{$0.font=StudioFont.bold;$0.badge?.color=Ink(0xFF0000);$0.rotation=8}
        XCTAssertEqual(session.design.layers[1],d.layers[1])
        session.add(StickerParts.emoji("☀️"))
        XCTAssertEqual(session.design.layers.count,3)
        let img=ArtworkRenderer.sticker(session.design,store:store)
        XCTAssertEqual(img.cgImage?.width,512)
        XCTAssertNotNil(ArtworkRenderer.alphaBounds(try XCTUnwrap(img.cgImage)))
        XCTAssertEqual(StickerParts.components("سطر أول\nسطر ثان",mode:.lines).count,2)
        XCTAssertEqual(StickerParts.components("صباح الخير",mode:.phrase).count,1)
        let templates=StickerTemplate.catalog()
        XCTAssertGreaterThanOrEqual(templates.count,30)
        XCTAssertTrue(templates.contains{$0.category=="ramadan"})
        XCTAssertTrue(templates.contains{$0.category=="eid"})
        XCTAssertTrue(templates.contains{$0.category=="dua"})
        XCTAssertTrue(templates.allSatisfy{$0.design.transparent})
        session.edit{$0.layers[0].text="صباح جميل"}
        session.selection=d.layers[0].id
        session.splitSelected()
        XCTAssertEqual(session.design.layers.count,4)
        session.undo()
        XCTAssertEqual(session.design.layers.count,3)
    }
    @MainActor func testCalligraphyImportRecolorAndPersistence() throws {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:temp)}
        let store=StudioStore(root:temp)
        let fmt=UIGraphicsImageRendererFormat();fmt.scale=1;fmt.opaque=false
        let ui=UIGraphicsImageRenderer(size:CGSize(width:200,height:100),format:fmt).image{ctx in
            UIColor.white.setFill();ctx.fill(CGRect(x:0,y:0,width:200,height:100))
            UIColor.black.setFill();ctx.fill(CGRect(x:50,y:30,width:100,height:40))
        }
        let asset=try store.importCalligraphy(try XCTUnwrap(ui.pngData()),title:"رمضان")
        XCTAssertEqual(StudioStore(root:temp).calligraphy.first?.title,"رمضان")
        let stripped=try CalligraphyProcessing.removeLightBackground(try XCTUnwrap(store.image(asset.file)))
        let cut=try XCTUnwrap(UIImage(data:stripped)?.cgImage)
        let bounds=try XCTUnwrap(ArtworkRenderer.alphaBounds(cut))
        XCTAssertLessThan(bounds.width,120)
        var d=asset.design();d.layers[0].artworkTint=true;d.layers[0].gradient=true
        let result=ArtworkRenderer.sticker(d,store:store)
        XCTAssertEqual(result.cgImage?.width,512)
        XCTAssertNotNil(ArtworkRenderer.alphaBounds(try XCTUnwrap(result.cgImage)))
    }

    @MainActor func testDenseAlphaStickerFitsWhatsApp() throws {
        // Dense, antialiased monochrome artwork: the old RGB-only quality
        // ladder cannot reliably reduce the independent alpha channel.
        let side=512
        var pixels=[UInt8](repeating:0,count:side*side*4)
        var seed:UInt32=0x12345678
        for y in 16..<496 { for x in 16..<496 {
            seed = 1664525 &* seed &+ 1013904223
            let i=(y*side+x)*4
            pixels[i+3]=UInt8(truncatingIfNeeded:seed >> 24)
        }}
        let image:CGImage?=pixels.withUnsafeMutableBytes{ptr in
            let context=CGContext(data:ptr.baseAddress,width:side,height:side,bitsPerComponent:8,bytesPerRow:side*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            return context?.makeImage()
        }
        let original=try XCTUnwrap(image)
        let data=try StickerTransfer.encodeSticker(original)
        XCTAssertLessThanOrEqual(data.count,99_500)
        XCTAssertTrue(data.starts(with:Array("RIFF".utf8)))
        let decoded=try XCTUnwrap(UIImage(data:data)?.cgImage)
        XCTAssertEqual(decoded.width,512);XCTAssertEqual(decoded.height,512)
        let bounds=try XCTUnwrap(ArtworkRenderer.alphaBounds(decoded))
        XCTAssertGreaterThan(bounds.width,460);XCTAssertGreaterThan(bounds.height,460)
        XCTAssertGreaterThan(bounds.minX,0);XCTAssertGreaterThan(bounds.minY,0)
    }
    @MainActor func testMaximizeSavedArtworkWithOutline() throws {
        let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=false
        let source=UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image{ctx in
            UIColor.black.setFill();ctx.fill(CGRect(x:165,y:165,width:182,height:182))
        }
        let result=StickerTransfer.preparedImage(source,maximize:true,whiteOutline:true)
        let bounds=try XCTUnwrap(ArtworkRenderer.alphaBounds(try XCTUnwrap(result.cgImage)))
        XCTAssertGreaterThan(bounds.width,460);XCTAssertLessThan(bounds.width,512)
        XCTAssertEqual(result.cgImage?.width,512)
        XCTAssertLessThanOrEqual(try StickerTransfer.webp(result).count,99_500)
        let unchanged=StickerTransfer.preparedImage(source,maximize:false)
        XCTAssertEqual(ArtworkRenderer.alphaBounds(try XCTUnwrap(unchanged.cgImage))?.width,182)
    }
}
