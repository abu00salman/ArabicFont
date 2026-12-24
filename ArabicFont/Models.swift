import SwiftUI
import UIKit
import Foundation

func tr(_ ar: String, _ en: String) -> String {
    let language = UserDefaults.standard.string(forKey: "language") ?? "system"
    return (language == "ar" || (language == "system" && Locale.preferredLanguages.first?.hasPrefix("ar") == true)) ? ar : en
}

struct Ink: Codable, Hashable {
    var r: Double; var g: Double; var b: Double; var a: Double = 1
    init(_ hex: UInt32, alpha: Double = 1) {
        r = Double((hex >> 16) & 255)/255; g = Double((hex >> 8) & 255)/255; b = Double(hex & 255)/255; a = alpha
    }
    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.r = Double(r); self.g = Double(g); self.b = Double(b); self.a = Double(a)
    }
    var ui: UIColor { UIColor(red: r, green: g, blue: b, alpha: a) }
    var color: Color { Color(red: r, green: g, blue: b, opacity: a) }
    static let paper = Ink(0xFFF9ED)
    static let dark = Ink(0x153E3A)
    static let gold = Ink(0xD5A64F)
    static let white = Ink(0xFFFFFF)
    static let black = Ink(0x111111)
}

enum LayerKind: String, Codable { case text, photo, shape }
enum TextAlign: String, CaseIterable, Codable { case leading, center, trailing
    var ui: NSTextAlignment { switch self { case .leading: return .natural; case .center: return .center; case .trailing: return .left } }
    var label: String { switch self { case .leading: return tr("بداية","Start"); case .center: return tr("وسط","Center"); case .trailing: return tr("نهاية","End") } }
}
enum ShapeKind: String, CaseIterable, Codable {
    case rounded, circle, rectangle, heart, star, sparkle, flower, swirl, rays
    var label: String {
        switch self {
        case .rounded: return tr("مستدير","Rounded")
        case .circle: return tr("دائرة","Ellipse")
        case .rectangle: return tr("مربع","Rectangle")
        case .heart: return tr("قلب","Heart")
        case .star: return tr("نجمة","Star")
        case .sparkle: return tr("لمعة","Sparkle")
        case .flower: return tr("زهرة","Flower")
        case .swirl: return tr("زخرفة","Swirl")
        case .rays: return tr("لمسات","Rays")
        }
    }
    var symbol: String {
        switch self {
        case .rounded:return "capsule.fill"
        case .circle:return "circle.fill"
        case .rectangle:return "square.fill"
        case .heart:return "heart.fill"
        case .star:return "star.fill"
        case .sparkle:return "sparkle"
        case .flower:return "camera.macro"
        case .swirl:return "scribble.variable"
        case .rays:return "sun.max"
        }
    }
    static let decorations:[Self] = [.heart,.star,.sparkle,.flower,.swirl,.rays,.circle]
}
enum BadgeShape: String, Codable, CaseIterable {
    case capsule, rounded, rectangle
    var label: String { switch self { case .capsule: return tr("كبسولة","Capsule"); case .rounded: return tr("مستدير","Rounded"); case .rectangle: return tr("مستطيل","Rectangle") } }
}
struct TextBadge: Codable, Equatable {
    var color = Ink(0x1656B7)
    var secondary = Ink(0x2879EA)
    var gradient = false
    var shape = BadgeShape.capsule
    var horizontal: Double = 0.42
    var vertical: Double = 0.17
    var border = Ink.white
    var borderWidth: Double = 0
    var roundness: Double = 0.30
    var stitched: Bool? = nil
}
struct DesignLayer: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: LayerKind = .text
    var text = "جمال الحرف"
    var font = "NotoKufiArabic-Bold"
    var size: Double = 105
    var color = Ink.dark
    var secondary = Ink.gold
    var gradient = false
    var outline = Ink.white
    var outlineWidth: Double = 0
    var outerOutline: Ink? = nil
    var outerOutlineWidth: Double? = nil
    var emojiSticker: Bool? = nil
    var gloss: Bool? = nil
    var shadow = Ink(0x000000, alpha: 0.4)
    var shadowRadius: Double = 0
    var shadowX: Double = 4
    var shadowY: Double = 7
    var alignment = TextAlign.center
    var tracking: Double = 0
    var lineSpacing: Double = 6
    var x: Double = 0.5
    var y: Double = 0.5
    var width: Double = 0.86
    var height: Double = 0.27
    var scale: Double = 1
    var rotation: Double = 0
    var opacity: Double = 1
    var hidden = false
    var locked = false
    var image: String? = nil
    var shape = ShapeKind.rounded
    var badge: TextBadge? = nil
    var artworkTitle: String? = nil
    var artworkTint: Bool? = nil
    var name: String {
        switch kind {
        case .text: return text.isEmpty ? tr("نص","Text") : String(text.prefix(42))
        case .photo: return artworkTitle ?? tr("صورة","Photo")
        case .shape: return shape.label
        }
    }
    static func photo(_ asset: String, aspect: Double) -> Self {
        var l = Self(kind: .photo); l.image = asset; l.width = 0.75; l.height = 0.75 / max(0.25, aspect); return l
    }
}
struct Design: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = tr("تصميم جديد","Untitled design")
    var width: Int = 1080
    var height: Int = 1080
    var background = Ink.paper
    var background2 = Ink.gold
    var backgroundGradient = false
    var transparent = false
    var backgroundImage: String? = nil
    var layers = [DesignLayer()]
    var updated = Date()
    var size: CGSize { CGSize(width: width, height: height) }
    static func blank(width: Int = 1080, height: Int = 1080, sticker: Bool = false) -> Design {
        var d = Design(); d.width = width; d.height = height; d.transparent = sticker
        if sticker {
            d.title = tr("ملصق جديد","New sticker")
            d.layers = [Self.stickerText(tr("صباح الخير","Good morning"),color:Ink(0x1656B7))]
        }
        return d
    }
    static func stickerText(_ text: String,color: Ink, y: Double = 0.5, size: Double = 66) -> DesignLayer {
        var l = DesignLayer()
        l.text = text; l.font = StudioFont.bold; l.size = size; l.color = .white
        l.width = 0.92; l.y = y; l.lineSpacing = 2
        l.shadow = Ink(0x000000,alpha:0.3); l.shadowRadius = 8; l.shadowX = 0; l.shadowY = 6
        var b = TextBadge(); b.color = color; b.secondary = color; l.badge = b
        return l
    }
    static var dhikrPhrases: [(String, Ink)] {
        [("سبحان الله",Ink(0x1352BA)),("الحمد لله",Ink(0xF47B11)),("لا إله إلا الله",Ink(0x8E36B1)),("الله أكبر",Ink(0x58962E))]
    }
    static func dhikrStack() -> Design {
        var d = blank(width:512,height:512,sticker:true)
        d.title = tr("أذكار ملونة","Colorful remembrance")
        d.layers = dhikrPhrases.enumerated().map { i, phrase in
            stickerText(phrase.0,color:phrase.1,y:0.17+Double(i)*0.22,size:55)
        }
        return d
    }
    static func dhikrSingles() -> [Design] {
        dhikrPhrases.map { phrase in
            var d = blank(width:512,height:512,sticker:true); d.title = phrase.0
            d.layers = [stickerText(phrase.0,color:phrase.1,size:72)]
            return d
        }
    }
}
struct DesignTemplate: Identifiable {
    let id: String
    let ar: String
    let en: String
    let category: String
    let design: Design
    var name: String { tr(ar,en) }
    func instantiate() -> Design { var d = design; d.id = UUID(); d.title = name; d.updated = Date(); return d }
    static func all() -> [Self] {
        func make(_ id: String, _ ar: String, _ en: String, _ cat: String, _ words: String, _ sub: String, _ bg: Ink, _ fg: Ink, _ accent: Ink, _ type: String, _ w: Int = 1080, _ h: Int = 1080, _ transparent: Bool = false) -> Self {
            var d = Design.blank(width:w,height:h,sticker:transparent)
            d.background = bg; d.background2 = accent; d.transparent = transparent
            var main = DesignLayer(); main.text = words; main.font = type; main.color = fg; main.y = sub.isEmpty ? 0.5 : 0.43; main.size = Double(w)*0.112
            if transparent { main.outlineWidth = 15; main.outline = .white; main.shadowRadius = 7 }
            d.layers = [main]
            if !sub.isEmpty {
                var small = DesignLayer(); small.text = sub; small.font = "NotoSansArabic-Regular"; small.color = accent; small.size = Double(w)*0.043; small.y = 0.69
                var rule = DesignLayer(kind:.shape); rule.color = accent; rule.width = 0.15; rule.height = 0.004; rule.y = 0.59; rule.shape = .rectangle
                d.layers += [rule,small]
            }
            return Self(id:id,ar:ar,en:en,category:cat,design:d)
        }
        return [
            make("quiet","اقتباس هادئ","Quiet quote","quotes","وبالحُبّ\nتحلو الحياة","كلمات من القلب",Ink(0xF8EFE0),Ink(0x23544E),Ink(0x9B7137),"NotoNaskhArabic-Bold"),
            make("night","ليلة مباركة","Blessed evening","greetings","ليلة مباركة","تقبّل الله منّا ومنكم",Ink(0x123B37),Ink(0xFFF0C7),Ink(0xD6AE64),"NotoNaskhArabic-Bold"),
            make("story","صباح جديد","New morning","social","صباح الخير","بداية جميلة لكل يوم",Ink(0xF5DFD8),Ink(0x7E3C37),Ink(0xA5554F),"NotoKufiArabic-Bold",1080,1920),
            make("minimal","هوية عصرية","Modern type","social","حروفٌ\nتحكي","ARABIC TYPOGRAPHY",Ink(0xEEECE5),Ink(0x222528),Ink(0x5E6D66),"NotoKufiArabic-Bold"),
            make("thanks","شكراً","Thank you","greetings","شكراً من القلب","لكل من يصنع الجمال",Ink(0xFEF4E6),Ink(0x9B4D39),Ink(0xA0793F),"NotoSansArabic-Bold"),
            make("salam","سلام","Salam","stickers","السلام عليكم","",.paper,Ink(0x19584E),.gold,"NotoKufiArabic-Bold",512,512,true),
            make("joy","مبروك","Congratulations","stickers","مبروك!","",.paper,Ink(0xBD4E6E),.gold,"NotoSansArabic-Bold",512,512,true),
            make("blessing","الحمد لله","Alhamdulillah","stickers","الحمد لله","",.paper,Ink(0x3165AF),.gold,"NotoNaskhArabic-Bold",512,512,true),
            Self(id:"dhikrStack",ar:"أذكار ملونة",en:"Colorful remembrance",category:"stickers",design:.dhikrStack()),
            Self(id:"badgeMorning",ar:"صباح الخير",en:"Good morning",category:"stickers",design:.blank(width:512,height:512,sticker:true))
        ]
    }
}
