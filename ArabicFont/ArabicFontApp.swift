import SwiftUI

@main @MainActor struct ArabicFontApp: App {
    @StateObject private var store = StudioStore()
    @StateObject private var fonts = FontLibrary()
    @AppStorage("language") private var language = "system"
    @AppStorage("appearance") private var appearance = "system"
    var body: some Scene {
        WindowGroup {
            StudioRoot(store:store,fonts:fonts)
                .id(language)
                .environment(\.layoutDirection, (language == "ar" || (language == "system" && Locale.preferredLanguages.first?.hasPrefix("ar") == true)) ? .rightToLeft : .leftToRight)
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
                .tint(StudioStyle.teal)
        }
    }
}
struct StudioRoot: View {
    @ObservedObject var store: StudioStore
    @ObservedObject var fonts: FontLibrary
    @State private var active: Design?
    @State private var create = false
    @State private var settings = false
    @State private var tab = 0
    var body: some View {
        TabView(selection:$tab) {
            NavigationStack {
                ProjectHome(store:store,open:{active = $0},new:{create = true})
                    .toolbar { ToolbarItem(placement:.primaryAction){Button{settings = true} label:{Image(systemName:"gearshape")}.accessibilityLabel(tr("الإعدادات","Settings"))} }
            }.tabItem { Label(tr("مشاريعي","Projects"),systemImage:"square.grid.2x2") }.tag(0)
            NavigationStack { FontBrowser(library:fonts,create:{face,sample in var d=Design.blank();d.layers[0].font=face.postScript;d.layers[0].text=sample;active=d}) }.tabItem {Label(tr("الخطوط","Fonts"),systemImage:"textformat")}.tag(1)
            NavigationStack { TemplatesView(store:store,open:{active = $0}) }.tabItem {Label(tr("القوالب","Templates"),systemImage:"rectangle.on.rectangle.angled")}.tag(2)
            NavigationStack { StickerLibrary(store:store,create:{active = .blank(width:512,height:512,sticker:true)},openDesign:{active=$0}) }.tabItem { Label(tr("الملصقات","Stickers"),systemImage:"face.smiling.inverse") }.tag(3)
        }
        .onOpenURL { url in
            do {
                let faces=try fonts.importFonts(url);tab=1
                store.error=tr("تمت إتاحة الخطوط: ","Fonts available: ")+faces.map(\.display).joined(separator:", ")
            } catch {store.error=error.localizedDescription}
        }
        .sheet(isPresented:$create){ CreateView { design in create = false; DispatchQueue.main.asyncAfter(deadline:.now()+0.35){active = design} } }
        .sheet(isPresented:$settings){SettingsView()}
        .fullScreenCover(item:$active){ design in EditorView(design:design,store:store,fonts:fonts) }
        .alert(tr("تنبيه","Notice"),isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error = nil}})) { Button(tr("تم","OK")){store.error = nil} } message:{Text(store.error ?? "")}
    }
}
