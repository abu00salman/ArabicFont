import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

struct StickerTemplate: Identifiable {
    let id: String
    let ar: String
    let en: String
    let category: String
    let design: Design
    var title: String { tr(ar,en) }
    func instantiate() -> Design { var d = design;d.id = UUID();d.updated = Date();d.title = title;return d }
    static let categories = [
        ("all","الكل","All"),("pop","ملونة ومرحة","Color pop"),("ramadan","رمضان","Ramadan"),("eid","العيد","Eid"),("dua","أدعية","Prayers"),("daily","يوميات","Daily"),("greetings","تهاني","Greetings"),("love","مشاعر","Love"),("favorites","المفضلة","Favorites"),("imported","مستوردة","Imported")
    ]
    static func catalog() -> [Self] {
        // Original composed typography: all words, ornaments and symbols are independent layers.
        func compose(_ id:String,_ ar:String,_ en:String,_ category:String,_ lines:[String],_ colors:[Ink],_ font:String,_ ornament:String? = nil,_ badge:Bool = false) -> Self {
            var d = Design.blank(width:512,height:512,sticker:true);d.title = ar
            let count = lines.count
            let spacing = count == 1 ? 0 : min(0.25,0.68/Double(count))
            let center = ornament == nil ? 0.5 : 0.57
            var layers = lines.enumerated().map { i,line -> DesignLayer in
                var l = DesignLayer()
                l.text = line;l.font = font;l.width = 0.93
                l.size = min(count == 1 ? 112 : 90, 465/(Double(max(2,line.count))*0.50+0.9))
                l.color = colors[i%colors.count];l.secondary = colors[(i+1)%colors.count]
                l.y = center+(Double(i)-Double(count-1)/2)*spacing
                l.shadow = Ink(0x111111,alpha:0.18); l.shadowRadius = 3;l.shadowY = 4;l.shadowX = 0
                if badge {
                    var b = TextBadge();b.color = l.color;b.secondary = l.secondary;b.gradient = true;b.horizontal = 0.35
                    l.badge = b;l.color = .white;l.font = StudioFont.bold
                } else {
                    l.outline = .white;l.outlineWidth = 2
                    l.gradient = i == 0 && colors.count>1
                }
                return l
            }
            if let ornament {
                var l = StickerParts.emoji(ornament);l.y = count == 1 ? 0.32 : 0.16;l.size = 56;l.width = 0.7
                layers.append(l)
            }
            d.layers = layers
            return Self(id:id,ar:ar,en:en,category:category,design:d)
        }
        let plum = Ink(0x582FB0),gold = Ink(0xD79120),ink = Ink(0x223B59),green = Ink(0x087D6B),orange = Ink(0xCB4F26),rose = Ink(0xB82D5C),blue = Ink(0x236EAA),black = Ink(0x191831)
        let naskh = "NotoNaskhArabic-Bold",kufi = "NotoKufiArabic-Bold",sans = "NotoSansArabic-Bold",nastaliq = "NotoNastaliqUrdu-Bold"
        let pop:[(String,String,String,[String],Int)] = [
            ("pop-evening","أسعد الله مساءكم","Have a lovely evening",["أسعد","الله","مساءكم"],0),
            ("pop-morning","صباح الورد","Good morning",["صباح","الورد"],1),
            ("pop-thanks","شكراً من القلب","Thank you",["شكراً","من القلب"],2),
            ("pop-blessing","بارك الله فيكم","Bless you",["بارك","الله","فيكم"],3),
            ("pop-welcome","يا هلا وغلا","Welcome",["يا هلا","وغلا"],4),
            ("pop-congrats","ألف مبروك","Congrats",["ألف","مبروك"],0),
            ("pop-eid","عيدكم سعيد","Happy Eid",["عيدكم","سعيد"],2),
            ("pop-prayer","الله يحفظكم","May God protect you",["الله","يحفظكم"],1)
        ]
        let colorful=pop.map{Self(id:$0.0,ar:$0.1,en:$0.2,category:"pop",design:PopStickerStyle.design($0.1,lines:$0.3,palette:$0.4))}
        return colorful + [
            compose("ramadan1","رمضان كريم","Ramadan Kareem","ramadan",["رَمَضَان","كَرِيم"],[gold,green],naskh,"🌙"),
            compose("ramadan2","أهلاً رمضان","Hello Ramadan","ramadan",["أهلاً","رمضان"],[plum,rose],nastaliq,"✨"),
            compose("ramadan3","رمضان مبارك","Blessed Ramadan","ramadan",["رمضان","مبارك"],[green,gold],kufi,"🌙"),
            compose("ramadan4","شهر الطاعات","Month of worship","ramadan",["شهر","الطاعات"],[gold,ink],naskh,"🕌"),
            compose("qadr","ليلة القدر","Laylat Al-Qadr","ramadan",["ليلة","القدر"],[blue,plum],nastaliq,"✨"),
            compose("siyam","صوماً مقبولاً","Accepted fasting","ramadan",["صوماً","مقبولاً"],[green,blue],naskh),
            compose("eid1","عيد مبارك","Eid Mubarak","eid",["عِيد","مُبَارَك"],[plum,gold],nastaliq,"✨"),
            compose("eid2","عيدكم سعيد","Happy Eid","eid",["عيدكم","سعيد"],[orange,rose],sans,"🎈"),
            compose("eid3","كل عام وأنتم بخير","Happy Eid greetings","eid",["كل عام","وأنتم","بخير"],[rose,plum,green],kufi),
            compose("eid4","تقبل الله منا ومنكم","May God accept","eid",["تَقَبَّلَ الله","مِنَّا وَمِنْكُم"],[green,gold],naskh),
            compose("dua1","الحمد لله","Praise be to God","dua",["الحمد","لله"],[green,gold],nastaliq),
            compose("dua2","سبحان الله","Glory be to God","dua",["سُبْحَانَ الله"],[ink,blue],naskh),
            compose("dua3","الله أكبر","God is greatest","dua",["الله أكبر"],[green,gold],naskh),
            compose("dua4","اللهم آمين","Amen","dua",["اللهم","آمين"],[plum,blue],naskh,"🤲"),
            compose("dua5","جزاك الله خيراً","God reward you","dua",["جزاك الله","خيراً"],[green,ink],naskh),
            compose("dua6","بسم الله الرحمن الرحيم","In the name of God","dua",["بِسْمِ اللَّهِ","الرَّحْمَٰنِ الرَّحِيمِ"],[black,gold],naskh),
            compose("dua7","استغفر الله","Seek forgiveness","dua",["أستغفر","الله"],[blue,ink],nastaliq),
            compose("daily1","صباح الخير","Good morning","daily",["صباح","الخير"],[plum,orange],sans,"☀️",true),
            compose("daily2","مساء الخير","Good evening","daily",["مساء","الخير"],[blue,plum],sans,"🌙",true),
            compose("daily3","السلام عليكم","Peace be upon you","daily",["السلام","عليكم"],[green,ink],naskh),
            compose("daily4","جمعة مباركة","Blessed Friday","daily",["جمعة","مباركة"],[blue,gold],naskh,"🌿"),
            compose("daily5","تصبحون على خير","Good night","daily",["تصبحون","على خير"],[ink,plum],sans,"🌙",true),
            compose("hello","أهلاً وسهلاً","Welcome","daily",["أهلاً","وسهلاً"],[rose,orange],nastaliq),
            compose("congrats","ألف مبروك","Congratulations","greetings",["ألف","مبروك"],[gold,plum],sans,"🎉"),
            compose("birthday","كل سنة وأنت بخير","Happy birthday","greetings",["كل سنة","وأنت بخير"],[rose,orange],sans,"🎂"),
            compose("thank","شكراً من القلب","Thank you","greetings",["شكراً","من القلب"],[rose,plum],nastaliq,"❤️"),
            compose("goodluck","بالتوفيق","Good luck","greetings",["بالتوفيق"],[blue,green],kufi,"✨"),
            compose("love1","أحبك","I love you","love",["أُحِبُّك"],[rose,orange],nastaliq,"❤️"),
            compose("love2","يا هلا","Hi there","love",["يا هلا"],[plum,rose],sans,"🥰",true),
            compose("love3","اشتقت لك","Miss you","love",["اشتقت","لك"],[rose,plum],naskh,"💜")
        ]
    }
}
struct StickerCatalogView: View {
    let store: StudioStore
    let open: (Design)->Void
    @ObservedObject var observed: StudioStore
    @AppStorage("sticker-template-favorites") private var savedFavorites = ""
    @State private var search = ""
    @State private var filter = "all"
    @State private var importing = false
    @State private var photo: PhotosPickerItem?
    @State private var message: String?
    private let templates = StickerTemplate.catalog()
    init(store:StudioStore,open:@escaping (Design)->Void) {self.store=store;self.observed=store;self.open=open}
    private var favorites: Set<String> {Set(savedFavorites.split(separator:"|").map(String.init))}
    private var filtered: [StickerTemplate] {
        templates.filter { t in
            (filter == "all" || filter == t.category || filter == "favorites" && favorites.contains(t.id)) &&
            (search.isEmpty || t.ar.localizedCaseInsensitiveContains(search) || t.en.localizedCaseInsensitiveContains(search) || search == "مخطوطة" || search == "مخطوطات")
        }
    }
    private func toggle(_ id:String) {
        var next = favorites
        if next.contains(id){next.remove(id)}else{next.insert(id)}
        savedFavorites = next.sorted().joined(separator:"|")
    }
    private var imported: [CalligraphyAsset] {
        guard filter == "all" || filter == "imported" || filter == "favorites" else{return []}
        return observed.calligraphy.filter{(filter != "favorites" || favorites.contains($0.id.uuidString)) && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || search=="مخطوطة")}
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    Button{importing=true}label:{Label(tr("استيراد مخطوطة","Import artwork"),systemImage:"square.and.arrow.down").frame(maxWidth:.infinity).padding(.vertical,8)}.primaryGlass()
                    PhotosPicker(selection:$photo,matching:.images){Image(systemName:"photo.on.rectangle.angled").font(.title2).padding(8)}.buttonStyle(.bordered)
                }
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(StickerTemplate.categories,id:\.0){ pair in
                            Button{filter=pair.0}label:{Text(tr(pair.1,pair.2)).font(.subheadline.weight(.semibold)).padding(.horizontal,14).padding(.vertical,9)}
                                .buttonStyle(.plain).background(filter == pair.0 ? StudioStyle.teal : .secondary.opacity(0.10),in:Capsule()).foregroundStyle(filter == pair.0 ? .white : .primary)
                        }
                    }
                }
                if !imported.isEmpty {
                    SectionTitle(title:tr("مخطوطاتك","Imported artwork"))
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],spacing:12) {
                        ForEach(imported){ a in
                            catalogCard(a.design(),name:a.title,favorite:favorites.contains(a.id.uuidString),open:{open(a.design())},toggle:{toggle(a.id.uuidString)})
                                .contextMenu{Button(role:.destructive){observed.removeCalligraphy(a)}label:{Label(tr("إزالة من المكتبة","Remove from library"),systemImage:"trash")}}
                        }
                    }
                }
                if !filtered.isEmpty {
                    SectionTitle(title:tr("مخطوطات قابلة للتعديل","Editable calligraphy"))
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],spacing:12) {
                        ForEach(filtered){ t in
                            catalogCard(t.design,name:t.title,favorite:favorites.contains(t.id),open:{open(t.instantiate())},toggle:{toggle(t.id)})
                        }
                    }
                }
                if filtered.isEmpty && imported.isEmpty {ContentUnavailableView(tr("لا توجد نتائج","No results"),systemImage:"magnifyingglass",description:Text(tr("جرّب البحث أو استورد مخطوطتك الخاصة.","Search or import your own artwork.")))}
            }.padding(18)
        }.navigationTitle(tr("المخطوطات","Calligraphy"))
        .searchable(text:$search,prompt:tr("رمضان، عيد، صباح، دعاء…","Ramadan, Eid, morning…"))
        .sheet(isPresented:$importing){FontDocumentPicker{ urls in
            var count=0, errors:[String]=[]
            for url in urls {do {
                _ = try observed.importCalligraphy(CalligraphyProcessing.read(url),title:url.deletingPathExtension().lastPathComponent);count += 1
            }catch{errors.append(url.lastPathComponent+": "+error.localizedDescription)}}
            importing=false; filter="imported";search=""
            message=tr("تم استيراد \(count) مخطوطة","Imported \(count) artwork(s)") + (errors.isEmpty ? "" : "\n"+errors.joined(separator:"\n"))
        }cancelled:{importing=false}}
        .onChange(of:photo){_,item in
            guard let item else{return}
            Task{@MainActor in defer{photo=nil};do{
                guard let data=try await item.loadTransferable(type:Data.self)else{throw StudioError.invalidImage}
                _ = try observed.importCalligraphy(data,title:tr("مخطوطة من الصور","Photo artwork"));filter="imported";search=""
            }catch{message=error.localizedDescription}}
        }
        .alert(tr("المخطوطات","Calligraphy"),isPresented:Binding(get:{message != nil},set:{if !$0{message=nil}})){Button(tr("تم","OK")){message=nil}}message:{Text(message ?? "")}
    }
    private func catalogCard(_ design:Design,name:String,favorite:Bool,open:@escaping ()->Void,toggle:@escaping ()->Void)->some View {
        VStack(alignment:.leading,spacing:6) {
            Button(action:open){
                ZStack {
                    RoundedRectangle(cornerRadius:19).fill(Color(uiColor:.secondarySystemGroupedBackground))
                    ArtworkView(design:design,store:store).padding(9)
                }.aspectRatio(1,contentMode:.fit)
            }.buttonStyle(.plain)
            HStack {
                Text(name).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength:2)
                Button(action:toggle){Image(systemName:favorite ? "heart.fill":"heart").foregroundStyle(favorite ? .pink : .secondary).padding(5)}.buttonStyle(.plain)
            }
        }.padding(8).background(Color(uiColor:.systemBackground),in:RoundedRectangle(cornerRadius:24))
            .overlay{RoundedRectangle(cornerRadius:24).strokeBorder(.primary.opacity(0.06))}
    }
}

struct StickerStartView: View {
    let create: (Design)->Void
    let store: StudioStore
    @AppStorage("language") private var language="system"
    @Environment(\.dismiss) private var dismiss
    @State private var phrase = "صباح الخير"
    @State private var mode = PartsMode.words
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Text(tr("ابدأ بعبارة","Start with a phrase")).font(.title2.bold())
                    TextEditor(text:$phrase).font(.title2.weight(.medium)).frame(minHeight:92,maxHeight:125).padding(9).background(.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:16))
                    Picker(tr("تقسيم النص","Text parts"),selection:$mode){ForEach(PartsMode.allCases){Text($0.title).tag($0)}}.pickerStyle(.segmented)
                    Text(tr("كل جزء سيكون عنصراً مستقلاً يمكنك تحريكه وتلوينه وتغيير خطه.","Each part becomes an independent element. Move, recolor and style it.")).font(.footnote).foregroundStyle(.secondary)
                    ArtworkCard(design:StickerParts.design(phrase,mode:mode),store:store).frame(height:225).frame(maxWidth:.infinity)
                    Button{create(StickerParts.design(phrase,mode:mode))}label:{Label(tr("تحرير الملصق","Edit sticker"),systemImage:"arrow.forward.circle").font(.headline).frame(maxWidth:.infinity).padding(12)}.primaryGlass()
                        .disabled(StickerParts.components(phrase,mode:mode).isEmpty)
                    Button{var d=Design.blank(width:512,height:512,sticker:true);d.layers=[];create(d)}label:{Label(tr("لوحة فارغة","Blank canvas"),systemImage:"square.dashed").frame(maxWidth:.infinity).padding(7)}.buttonStyle(.bordered)
                }.padding(21)
            }.scrollDismissesKeyboard(.interactively).navigationTitle(tr("ملصق جديد","New sticker")).navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.cancellationAction){Button(tr("إلغاء","Cancel")){dismiss()}}}
        }
    }
}
struct EmojiChooser: View {
    let choose:(DesignLayer)->Void
    let canvasWidth:Double
    @Environment(\.dismiss) private var dismiss
    @State private var custom=""
    @State private var stickerStyle=true
    @State private var decorations=false
    private func emojiLayer(_ text:String)->DesignLayer {
        var layer=StickerParts.emoji(text);layer.size=canvasWidth*0.19
        if !stickerStyle {layer.emojiSticker=false;layer.outlineWidth=0;layer.outerOutlineWidth=0}
        else {layer.outlineWidth=canvasWidth*0.010;layer.outerOutlineWidth=canvasWidth*0.004}
        return layer
    }
    private let emoji = ["😀","😂","🥹","😍","🥰","😘","😎","🤩","😊","🤍","❤️","💜","🩷","💛","💙","💚","🔥","✨","⭐️","🌙","☀️","🌟","🎉","🎊","🎁","🎈","🎂","🌹","🌷","🌿","🪴","🕌","🕋","📿","🤲","🙏","👍","👏","🙌","💪","🤝","🫶","👋","☕️","🍃","🦋","🕊️","💐","🏆","💯","✅","❣️","💎","🥳","🤔","😴","🌸","🍀","🦅","🇸🇦"]
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:17){
                    Picker(tr("النوع","Kind"),selection:$decorations) {
                        Text(tr("إيموجي","Emoji")).tag(false)
                        Text(tr("زخارف ملونة","Decorations")).tag(true)
                    }.pickerStyle(.segmented)
                    if decorations {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:12) {
                            ForEach(Array(ShapeKind.decorations.enumerated()),id:\.offset) { index,kind in
                                Button {
                                    choose(PopStickerStyle.decoration(kind,index:index,canvasWidth:canvasWidth));dismiss()
                                } label:{
                                    VStack(spacing:8) {
                                        Image(systemName:kind.symbol).font(.system(size:35,weight:.semibold))
                                            .foregroundStyle(LinearGradient(colors:[PopStickerStyle.lights[index%5].color,PopStickerStyle.colors[index%5].color],startPoint:.topLeading,endPoint:.bottomTrailing))
                                        Text(kind.label).font(.caption).foregroundStyle(.primary)
                                    }.frame(maxWidth:.infinity,minHeight:82).background(.secondary.opacity(0.075),in:RoundedRectangle(cornerRadius:16))
                                }.buttonStyle(.plain)
                            }
                        }
                    } else {
                        Toggle(tr("حد ملصق أبيض حول الإيموجي","White sticker outline"),isOn:$stickerStyle).tint(StudioStyle.teal)
                        HStack{
                            TextField(tr("اكتب أي إيموجي","Type any emoji"),text:$custom).textFieldStyle(.roundedBorder)
                            Button(tr("أضف","Add")){choose(emojiLayer(String(custom.prefix(20))));dismiss()}.disabled(custom.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).buttonStyle(.borderedProminent)
                        }
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:6),spacing:8){ForEach(emoji,id:\.self){character in
                            Button{choose(emojiLayer(character));dismiss()}label:{Text(character).font(.system(size:32)).frame(maxWidth:.infinity,minHeight:46).background(.secondary.opacity(0.07),in:RoundedRectangle(cornerRadius:13))}.buttonStyle(.plain)
                        }}
                    }
                }.padding(18)
            }.navigationTitle(tr("الإيموجي","Emoji")).navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
        }
    }
}
