import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit

enum StudioStyle {
    static let teal = Color(red:0.32,green:0.22,blue:0.76)
    static let gold = Color(red:0.99,green:0.66,blue:0.22)
    static let paper = Color(red:0.98,green:0.96,blue:0.91)
    static let ink = Color(red:0.18,green:0.12,blue:0.35)
}
extension View {
    @ViewBuilder func studioGlass(interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive { self.glassEffect(.regular.interactive(),in:.capsule) }
            else { self.glassEffect(.regular,in:.capsule) }
        } else { self.background(.thinMaterial,in:Capsule()) }
    }
    @ViewBuilder func primaryGlass() -> some View {
        if #available(iOS 26.0, *) { self.buttonStyle(.glassProminent) }
        else { self.buttonStyle(.borderedProminent) }
    }
}
struct SectionTitle: View {
    let title: String
    var detail: String? = nil
    var body: some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).font(.title2.bold())
            if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct Checkerboard: View {
    var body: some View {
        Canvas { context,size in
            let step: CGFloat = 10
            for row in 0..<Int(ceil(size.height/step)) {
                for col in 0..<Int(ceil(size.width/step)) {
                    let color = (row+col)%2 == 0 ? Color(white:0.87) : Color(white:0.96)
                    context.fill(Path(CGRect(x:CGFloat(col)*step,y:CGFloat(row)*step,width:step,height:step)),with:.color(color))
                }
            }
        }.accessibilityHidden(true)
    }
}
struct ArtworkCard: View {
    let design: Design
    let store: StudioStore
    var body: some View {
        ZStack {
            if design.transparent { Checkerboard() } else { design.background.color }
            ArtworkView(design:design,store:store)
        }.aspectRatio(CGFloat(design.width)/CGFloat(design.height),contentMode:.fit)
            .clipShape(RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(.primary.opacity(0.08)) }
    }
}
struct ActionLabel: View {
    let title: String
    let icon: String
    var body: some View { Label(title,systemImage:icon).font(.subheadline.weight(.semibold)).padding(.vertical,7).padding(.horizontal,6) }
}
struct FontBrowser: View {
    @ObservedObject var library: FontLibrary
    var choose: ((FontFace)->Void)? = nil
    var create: ((FontFace, String)->Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var sample = "جمال الحرف العربي"
    @State private var category = "all"
    @State private var importing = false
    @State private var message: String?
    @State private var importResult: [FontFace] = []
    @State private var importErrors: [String] = []
    private var categories: [(String,String)] { [
        ("all",tr("الكل","All")),("favorites",tr("المفضلة","Favorites")),("kufi",tr("كوفي","Kufi")),("naskh",tr("نسخ","Naskh")),("sans",tr("عصري","Modern")),("nastaliq",tr("نستعليق","Nastaliq")),("custom",tr("مستوردة","Imported")),("system",tr("النظام","System"))
    ] }
    private var filtered: [FontFace] {
        library.faces.filter { f in
            (category == "all" || (category == "favorites" && library.favorites.contains(f.id)) || f.category == category) &&
            (search.isEmpty || f.display.localizedCaseInsensitiveContains(search) || f.categoryName.localizedCaseInsensitiveContains(search))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                VStack(alignment:.leading,spacing:9) {
                    Text(tr("جرّب حروفك","Try your own words")).font(.headline)
                    TextField(tr("اكتب نص المعاينة","Preview text"),text:$sample,axis:.vertical)
                        .font(.system(size:22,weight:.medium)).padding(13)
                        .background(.background,in:RoundedRectangle(cornerRadius:14))
                    Text(tr("\(library.faces.count) خطاً متاحاً على جهازك","\(library.faces.count) fonts on your device")).font(.footnote).foregroundStyle(.secondary)
                }.padding(18).background(StudioStyle.teal.opacity(0.09),in:RoundedRectangle(cornerRadius:22))
                Button { importing = true } label:{
                    Label(tr("استيراد خط من الملفات","Import fonts from Files"),systemImage:"plus.circle.fill")
                        .font(.headline).frame(maxWidth:.infinity).padding(9)
                }.primaryGlass()
                if !importResult.isEmpty || !importErrors.isEmpty {
                    VStack(alignment:.leading,spacing:8) {
                        if !importResult.isEmpty {
                            Label(tr("تمت إتاحة \(importResult.count) خط","\(importResult.count) font(s) available"),systemImage:"checkmark.circle.fill").font(.headline).foregroundStyle(StudioStyle.teal)
                            Text(importResult.map(\.display).joined(separator:" • ")).font(.caption).textSelection(.enabled)
                            if let first = importResult.first {
                                Button(tr("استخدم الخط الآن","Use imported font")) { apply(first) }.buttonStyle(.borderedProminent)
                            }
                        }
                        ForEach(Array(importErrors.enumerated()),id:\.offset) { _, error in Text(error).font(.caption).foregroundStyle(.red).textSelection(.enabled) }
                        Button(tr("إخفاء","Dismiss")) { importResult = []; importErrors = [] }.font(.caption)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(13).background(.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:15))
                }
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(categories,id:\.0) { pair in Button { category = pair.0 } label: {
                            Text(pair.1).font(.subheadline.weight(.medium)).padding(.horizontal,14).padding(.vertical,10)
                        }.buttonStyle(.plain).background(category == pair.0 ? StudioStyle.teal : Color.secondary.opacity(0.09),in:Capsule()).foregroundStyle(category == pair.0 ? .white : .primary) }
                    }
                }
                if filtered.isEmpty { ContentUnavailableView(tr("لا توجد خطوط","No fonts found"),systemImage:"textformat",description:Text(tr("جرّب البحث أو استورد خطاً جديداً.","Try searching or importing a font."))) }
                LazyVStack(spacing:10) {
                    ForEach(filtered) { face in
                        HStack(alignment:.center,spacing:12) {
                            Button {
                                apply(face)
                            } label: {
                                VStack(alignment:.leading,spacing:5) {
                                    Text(sample.isEmpty ? "جمال الحرف العربي" : sample)
                                        .font(StudioFont.preview(face.postScript,size:29)).lineLimit(2).minimumScaleFactor(0.55)
                                        .frame(maxWidth:.infinity,minHeight:52,alignment:.leading)
                                    HStack { Text(face.display).font(.caption.weight(.medium)).lineLimit(1); Spacer(); Text(face.categoryName).font(.caption2).foregroundStyle(.secondary) }
                                }.foregroundStyle(.primary)
                            }.buttonStyle(.plain)
                            Button { library.toggle(face) } label: {
                                Image(systemName:library.favorites.contains(face.id) ? "heart.fill" : "heart").font(.title3).foregroundStyle(library.favorites.contains(face.id) ? Color.pink : .secondary).frame(width:42,height:44)
                            }.buttonStyle(.plain).accessibilityLabel(tr("المفضلة","Favorite"))
                        }.padding(14).background(.background,in:RoundedRectangle(cornerRadius:19)).overlay { RoundedRectangle(cornerRadius:19).strokeBorder(.primary.opacity(0.075)) }
                    }
                }
            }.padding(18)
        }
        .navigationTitle(tr("مكتبة الخطوط","Font library"))
        .searchable(text:$search,prompt:tr("ابحث عن خط","Search fonts"))
        .toolbar {
            if choose != nil { ToolbarItem(placement:.cancellationAction) { Button(tr("إغلاق","Close")) { dismiss() } } }
            ToolbarItem(placement:.primaryAction) { Button { importing = true } label:{ Label(tr("استيراد","Import"),systemImage:"square.and.arrow.down") } }
        }
        .sheet(isPresented:$importing) {
            FontDocumentPicker { urls in
                var result: [FontFace] = []; var errors:[String] = []
                for url in urls {
                    do { result += try library.importFonts(url) }
                    catch { errors.append(url.lastPathComponent + ": " + error.localizedDescription) }
                }
                importResult = result; importErrors = errors; search = ""
                category = result.contains(where:{$0.imported}) ? "custom" : "all"
                importing = false
            } cancelled: { importing = false }
            .ignoresSafeArea()
        }.alert(tr("الخطوط","Fonts"),isPresented:Binding(get:{message != nil},set:{if !$0 {message = nil}})) { Button(tr("تم","OK")){ message = nil } } message:{Text(message ?? "")}
    }
    private func apply(_ face: FontFace) {
        if let choose { choose(face); dismiss() }
        else if let create { create(face, sample.isEmpty ? "جمال الحرف العربي" : sample) }
        else { UIPasteboard.general.string = sample; message = tr("تم نسخ النص","Text copied") }
    }
}
struct FontDocumentPicker: UIViewControllerRepresentable {
    let picked: ([URL]) -> Void
    let cancelled: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Copy into our sandbox so iCloud/Files URLs and security-scoped bookmarks
        // aren't retained or registered directly. Broad filtering allows mislabelled OTF files.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes:[.item],asCopy:true)
        picker.allowsMultipleSelection = true
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller:UIDocumentPickerViewController,context:Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var parent: FontDocumentPicker
        init(_ parent: FontDocumentPicker) { self.parent = parent }
        func documentPicker(_ controller: UIDocumentPickerViewController,didPickDocumentsAt urls: [URL]) { parent.picked(urls) }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { parent.cancelled() }
    }
}
struct ProjectHome: View {
    @ObservedObject var store: StudioStore
    let open: (Design)->Void
    let new: ()->Void
    @State private var confirmDelete: Design?
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:24) {
                VStack(alignment:.leading,spacing:15) {
                    HStack { Image(systemName:"pencil.and.outline").font(.title2); Spacer(); Text("ARABIC FONT PRO").font(.caption2.weight(.semibold)).tracking(1.5) }
                    Text(tr("للحرف مساحة.","Make room\nfor the letter.")).font(.custom("NotoKufiArabic-Bold",size:36,relativeTo:.largeTitle)).lineSpacing(0)
                    Text(tr("صمّم كلماتك بطابعك الخاص","Create typography with your own signature.")).font(.subheadline).foregroundStyle(.white.opacity(0.77))
                    Button(action:new) { Label(tr("تصميم جديد","New design"),systemImage:"plus").font(.headline).frame(maxWidth:.infinity).padding(12) }
                        .tint(StudioStyle.gold).primaryGlass()
                }
                .padding(23).foregroundStyle(.white)
                .background {
                    ZStack(alignment:.bottomTrailing) {
                        LinearGradient(colors:[StudioStyle.ink,StudioStyle.teal],startPoint:.topLeading,endPoint:.bottomTrailing)
                        Text("ض").font(.custom("NotoNaskhArabic-Bold",size:210)).foregroundStyle(.white.opacity(0.055)).offset(x:20,y:57).allowsHitTesting(false)
                    }
                }.clipShape(RoundedRectangle(cornerRadius:28))
                SectionTitle(title:tr("مشاريعي","My projects"),detail:tr("أعمالك محفوظة على جهازك","Your work, saved on this device"))
                if store.projects.isEmpty {
                    VStack(spacing:10) {
                        Image(systemName:"rectangle.stack.badge.plus").font(.system(size:35,weight:.light)).foregroundStyle(StudioStyle.teal)
                        Text(tr("ابدأ أول تصميم","Make your first design")).font(.headline)
                        Button(tr("إنشاء مشروع","Create project"),action:new).buttonStyle(.bordered)
                    }.frame(maxWidth:.infinity).padding(25).background(.quaternary.opacity(0.5),in:RoundedRectangle(cornerRadius:20))
                } else {
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:13),GridItem(.flexible(),spacing:13)],spacing:17) {
                        ForEach(store.projects) { d in
                            Button { open(d) } label: {
                                VStack(alignment:.leading,spacing:8) {
                                    ArtworkCard(design:d,store:store).frame(height:145)
                                    Text(d.title).font(.headline).lineLimit(1)
                                    Text(d.updated,style:.date).font(.caption).foregroundStyle(.secondary)
                                }.frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(.primary)
                            }.buttonStyle(.plain)
                                .contextMenu {
                                    Button { open(store.duplicate(d)) } label:{Label(tr("نسخ","Duplicate"),systemImage:"plus.square.on.square")}
                                    Button(role:.destructive){confirmDelete = d} label:{Label(tr("حذف","Delete"),systemImage:"trash")}
                                }
                        }
                    }
                }
                SectionTitle(title:tr("إلهام سريع","Quick inspiration"))
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:12) {
                        ForEach(DesignTemplate.all().prefix(4)) { template in
                            Button { open(template.instantiate()) } label: {
                                VStack(alignment:.leading,spacing:7) {
                                    ArtworkCard(design:template.design,store:store).frame(height:150)
                                    Text(template.name).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                }.frame(width:160)
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(18)
        }.navigationTitle(tr("الخط العربي","Arabic Font"))
        .confirmationDialog(tr("حذف المشروع؟","Delete project?"),isPresented:Binding(get:{confirmDelete != nil},set:{if !$0 {confirmDelete = nil}}),titleVisibility:.visible) {
            Button(tr("حذف","Delete"),role:.destructive) { if let d = confirmDelete { store.delete(d) }; confirmDelete = nil }
        }
    }
}
struct TemplatesView: View {
    let store: StudioStore
    let open: (Design)->Void
    @State private var filter = "all"
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:17) {
                SectionTitle(title:tr("ابدأ بفكرة","Start with inspiration"),detail:tr("كل قالب قابل للتعديل بالكامل","Every template is fully editable"))
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach([("all",tr("الكل","All")),("quotes",tr("اقتباسات","Quotes")),("greetings",tr("تهاني","Greetings")),("social",tr("منشورات","Social")),("stickers",tr("ملصقات","Stickers"))],id:\.0) { item in
                            Button { filter = item.0 } label:{ Text(item.1).padding(.horizontal,15).padding(.vertical,10).font(.subheadline.weight(.medium)) }
                                .buttonStyle(.plain).background(filter == item.0 ? StudioStyle.teal : .secondary.opacity(0.1),in:Capsule()).foregroundStyle(filter == item.0 ? .white : .primary)
                        }
                    }
                }
                LazyVGrid(columns:[GridItem(.flexible(),spacing:13),GridItem(.flexible(),spacing:13)],spacing:20) {
                    ForEach(DesignTemplate.all().filter{filter == "all" || $0.category == filter}) { template in
                        Button { open(template.instantiate()) } label: {
                            VStack(alignment:.leading,spacing:8) {
                                ArtworkCard(design:template.design,store:store).frame(height:175)
                                Text(template.name).font(.headline).foregroundStyle(.primary)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(18)
        }.navigationTitle(tr("القوالب","Templates"))
    }
}
struct CreateView: View {
    let create:(Design)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var w = "1080"
    @State private var h = "1080"
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    SectionTitle(title:tr("اختر مساحة العمل","Choose a canvas"))
                    ForEach([("square",tr("منشور مربع","Square post"),1080,1080),("rectangle.portrait",tr("قصة / ستوري","Story"),1080,1920),("rectangle",tr("منشور أفقي","Landscape"),1920,1080),("sparkle",tr("ملصق","Sticker"),512,512)],id:\.0) { item in
                        Button { create(.blank(width:item.2,height:item.3,sticker:item.2 == 512)) } label:{
                            HStack(spacing:14) { Image(systemName:item.0).font(.title2).frame(width:42); VStack(alignment:.leading){Text(item.1).font(.headline);Text("\(item.2) × \(item.3) px").font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.forward").font(.caption).foregroundStyle(.secondary) }.padding(17).background(.background,in:RoundedRectangle(cornerRadius:16)).overlay{RoundedRectangle(cornerRadius:16).strokeBorder(.primary.opacity(0.1))}
                        }.buttonStyle(.plain)
                    }
                    SectionTitle(title:tr("حجم مخصص","Custom size"))
                    HStack { TextField(tr("العرض","Width"),text:$w).keyboardType(.numberPad).textFieldStyle(.roundedBorder);Text("×");TextField(tr("الارتفاع","Height"),text:$h).keyboardType(.numberPad).textFieldStyle(.roundedBorder) }
                    Button { if let width = Int(w),let height = Int(h) { create(.blank(width:width,height:height)) } } label:{Label(tr("إنشاء","Create"),systemImage:"plus").frame(maxWidth:.infinity)}.primaryGlass()
                        .disabled(!(128...4096).contains(Int(w) ?? 0) || !(128...4096).contains(Int(h) ?? 0))
                }.padding(20)
            }.navigationTitle(tr("تصميم جديد","New design")).toolbar { ToolbarItem(placement:.cancellationAction){Button(tr("إلغاء","Cancel")){dismiss()}} }
        }.presentationDetents([.large])
    }
}
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("language") private var language = "system"
    @AppStorage("appearance") private var appearance = "system"
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing:9) {
                        Image(systemName:"face.smiling.inverse").font(.system(size:54,weight:.bold)).foregroundStyle(.white).frame(width:98,height:98).background(StudioStyle.teal,in:RoundedRectangle(cornerRadius:26))
                        Text("Sticker Pro").font(.title2.bold())
                        Text("استوديو الملصقات والمخطوطات").font(.subheadline)
                        Text("iRaMzi © 2026").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity).padding(.vertical,18)
                }
                Section(tr("التفضيلات","Preferences")) {
                    Picker(tr("اللغة","Language"),selection:$language) { Text(tr("لغة النظام","System")).tag("system");Text("العربية").tag("ar");Text("English").tag("en") }
                    Picker(tr("المظهر","Appearance"),selection:$appearance) { Text(tr("لغة النظام","System")).tag("system");Text(tr("فاتح","Light")).tag("light");Text(tr("داكن","Dark")).tag("dark") }
                }
                Section(tr("الخصوصية والخطوط","Privacy & Fonts")) {
                    Text(tr("الملفات والتصاميم والخطوط محفوظة محلياً. لا حسابات أو اتصال مطلوب.","Projects, photos and imported fonts stay on your device. No account or internet needed."))
                    Text(tr("خطوط Noto المرخّصة بموجب SIL Open Font License 1.1. خطوط النظام تخضع لترخيص Apple. استورد فقط الخطوط التي تملك حق استخدامها.","Noto fonts use SIL Open Font License 1.1. System fonts follow Apple terms. Import fonts you have rights to use."))
                    if let path = Bundle.main.url(forResource:"LICENSE",withExtension:"txt"),let txt = try? String(contentsOf:path,encoding:.utf8) {
                        NavigationLink(tr("نص تراخيص Noto","Noto license text")) { ScrollView { Text(txt).font(.caption).textSelection(.enabled).padding() }.navigationTitle(tr("التراخيص","Licenses")) }
                    }
                }
            }.navigationTitle(tr("الإعدادات","Settings")).toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
        }
    }
}
