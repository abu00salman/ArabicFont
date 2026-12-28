import SwiftUI
import UniformTypeIdentifiers

@main @MainActor struct StickerProApp: App {
    @StateObject private var store = StudioStore()
    @StateObject private var fonts = FontLibrary()
    @AppStorage("language") private var language = "system"
    @AppStorage("appearance") private var appearance = "system"
    var body: some Scene {
        WindowGroup {
            StickerProRoot(store:store,fonts:fonts)
                .id(language)
                .environment(\.layoutDirection, (language == "ar" || (language == "system" && Locale.preferredLanguages.first?.hasPrefix("ar") == true)) ? .rightToLeft : .leftToRight)
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
                .tint(StudioStyle.teal)
        }
    }
}
struct StickerProRoot: View {
    @ObservedObject var store: StudioStore
    @ObservedObject var fonts: FontLibrary
    @State private var active: Design?
    @State private var pending: Design?
    @State private var create = false
    @State private var settings = false
    @State private var tab = 0
    var body: some View {
        TabView(selection:$tab) {
            NavigationStack {
                StickerHome(store:store,open:{active=$0},new:{create=true},catalog:{tab=1},stickers:{tab=2})
                    .toolbar{ToolbarItem(placement:.primaryAction){Button{settings=true}label:{Image(systemName:"gearshape")}.accessibilityLabel(tr("الإعدادات","Settings"))}}
            }.tabItem{Label(tr("استوديو","Studio"),systemImage:"wand.and.stars")}.tag(0)
            NavigationStack{StickerCatalogView(store:store,open:{active=$0})}.tabItem{Label(tr("مخطوطات","Calligraphy"),systemImage:"square.grid.2x2")}.tag(1)
            NavigationStack{StickerLibrary(store:store,create:{create=true},openDesign:{active=$0})}.tabItem{Label(tr("ملصقاتي","Stickers"),systemImage:"face.smiling.inverse")}.tag(2)
            NavigationStack{FontBrowser(library:fonts,create:{face,sample in var d=StickerParts.design(sample,mode:.phrase);if !d.layers.isEmpty{d.layers[0].font=face.postScript};active=d})}.tabItem{Label(tr("خطوط","Fonts"),systemImage:"textformat")}.tag(3)
        }
        .onOpenURL { url in
            do {
                if ["ttf","otf","ttc","zip"].contains(url.pathExtension.lowercased()) {
                    let faces=try fonts.importFonts(url);tab=3
                    store.error=tr("تم استيراد الخطوط: ","Imported fonts: ")+faces.map(\.display).joined(separator:", ")
                }else{
                    let artwork=try store.importCalligraphy(CalligraphyProcessing.read(url),title:url.deletingPathExtension().lastPathComponent);active=artwork.design();tab=1
                }
            }catch{store.error=error.localizedDescription}
        }
        .sheet(isPresented:$create,onDismiss:{if let design=pending{pending=nil;active=design}}){StickerStartView(create:{pending=$0;create=false},store:store)}
        .sheet(isPresented:$settings){SettingsView()}
        .fullScreenCover(item:$active){design in EditorView(design:design,store:store,fonts:fonts)}
        .alert(tr("تنبيه","Notice"),isPresented:Binding(get:{store.error != nil},set:{if !$0{store.error=nil}})){Button(tr("تم","OK")){store.error=nil}}message:{Text(store.error ?? "")}
    }
}
struct StickerHome: View {
    @ObservedObject var store: StudioStore
    let open:(Design)->Void
    let new:()->Void
    let catalog:()->Void
    let stickers:()->Void
    private let featured = StickerTemplate.catalog().filter{["pop-evening","pop-morning","pop-thanks","pop-blessing","daily1","ramadan1","eid1","dua4","love1","congrats"].contains($0.id)}
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:23) {
                hero
                HStack(spacing:12) {
                    quick(tr("المخطوطات","Calligraphy"),icon:"textformat.alt",color:StudioStyle.teal,action:catalog)
                    quick(tr("ملصقاتي","My stickers"),icon:"face.smiling",color:StudioStyle.gold,action:stickers)
                }
                if !store.projects.isEmpty {
                    SectionTitle(title:tr("تصاميمك","Your designs"))
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],spacing:13){
                        ForEach(store.projects){ d in
                            VStack(alignment:.leading,spacing:6){
                                Button{open(d)}label:{ArtworkCard(design:d,store:store)}.buttonStyle(.plain)
                                HStack{Text(d.title).font(.subheadline.weight(.medium)).lineLimit(1);Spacer()
                                    Menu{Button{open(store.duplicate(d))}label:{Label(tr("نسخ","Duplicate"),systemImage:"plus.square.on.square")}
                                        Button(role:.destructive){store.delete(d)}label:{Label(tr("حذف","Delete"),systemImage:"trash")}
                                    }label:{Image(systemName:"ellipsis.circle").font(.title3)}
                                }
                            }
                        }
                    }
                }
                HStack{SectionTitle(title:tr("ابدأ من تصميم جاهز","Start from a template"));Button(tr("عرض الكل","See all"),action:catalog).font(.subheadline.weight(.semibold))}
                LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],spacing:12){
                    ForEach(featured){t in
                        Button{open(t.instantiate())}label:{
                            VStack(alignment:.leading,spacing:6){
                                ZStack{RoundedRectangle(cornerRadius:16).fill(.secondary.opacity(0.075));ArtworkView(design:t.design,store:store).padding(8)}.aspectRatio(1,contentMode:.fit)
                                Text(t.title).font(.subheadline.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(18)
        }.navigationTitle("Sticker Pro")
    }
    private var hero:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                VStack(alignment:.leading,spacing:7){
                    Text(tr("كل كلمة، بطابعك.","Every word, your style.")).font(.system(size:27,weight:.bold))
                    Text(tr("صمّم ملصقات عربية مميزة.","Create expressive Arabic stickers.")).font(.subheadline).foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength:4)
                VStack(spacing:6) {
                    Text("صباح").font(.system(size:23,weight:.heavy)).padding(.horizontal,14).padding(.vertical,5).background(Color.orange,in:Capsule()).rotationEffect(.degrees(-7))
                    Text("الخير").font(.custom("NotoNaskhArabic-Bold",size:27)).padding(.horizontal,17).padding(.vertical,3).background(.white,in:Capsule()).foregroundStyle(StudioStyle.teal).rotationEffect(.degrees(5))
                    Text("☀️").font(.title)
                }
            }
            Button(action:new){Label(tr("إنشاء ملصق","Create sticker"),systemImage:"plus.circle.fill").font(.headline).frame(maxWidth:.infinity).padding(12)}.tint(.white).foregroundStyle(StudioStyle.teal).buttonStyle(.borderedProminent)
        }.padding(18).foregroundStyle(.white)
            .background(LinearGradient(colors:[StudioStyle.ink,StudioStyle.teal,Color(red:0.48,green:0.27,blue:0.85)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:29))
    }
    private func quick(_ title:String,icon:String,color:Color,action:@escaping ()->Void)->some View {
        Button(action:action){VStack(alignment:.leading,spacing:10){Image(systemName:icon).font(.title2).foregroundStyle(color);Text(title).font(.headline).foregroundStyle(.primary);}.frame(maxWidth:.infinity,alignment:.leading).padding(15).background(color.opacity(0.09),in:RoundedRectangle(cornerRadius:20))}.buttonStyle(.plain)
    }
}
