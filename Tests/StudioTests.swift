import XCTest
import UIKit
import CoreText
@testable import ArabicFont

final class StudioTests:XCTestCase {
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
}
