import SwiftUI
import UIKit
import Photos

struct StickerLibrary: View {
    @ObservedObject var store: StudioStore
    let create: () -> Void
    let openDesign: (Design) -> Void
    @State private var selected: Set<UUID> = []
    @State private var title = "iRaMzi Stickers"
    @State private var message: String?
    @State private var busy = false
    @State private var maximize = true
    @State private var whiteOutline = false
    @State private var preparedCount = 0
    @State private var totalCount = 0
    @State private var selecting = false
    @State private var detail: StickerRecord?
    @State private var pendingEdit: Design?
    @State private var favoriteOnly = false
    @State private var singleSticker: StickerRecord?
    private var visible: [StickerRecord] { store.stickers.filter{!favoriteOnly || $0.favorite == true} }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                VStack(alignment:.leading,spacing:12) {
                    SectionTitle(title:tr("استوديو الملصقات","Sticker studio"),detail:tr("اكتب، لوّن، وكبّر ملصقك ثم شاركه.","Write, style, size and share your sticker."))
                    Button(action:create){Label(tr("ملصق جديد","New sticker"),systemImage:"plus").frame(maxWidth:.infinity).padding(10)}.primaryGlass()
                    Button { openDesign(.dhikrStack()) } label: {
                        HStack(spacing:12) {
                            ArtworkCard(design:.dhikrStack(),store:store).frame(width:76,height:76)
                            VStack(alignment:.leading,spacing:5) {
                                Text(tr("أذكار بألوان","Colorful remembrance")).font(.headline)
                                Text(tr("أربع عبارات بخلفيات مستقلة • قابل للتعديل","Four editable colored phrases")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName:"chevron.forward").font(.caption.weight(.semibold))
                        }.padding(10).background(.background,in:RoundedRectangle(cornerRadius:16))
                    }.buttonStyle(.plain)
                    Button { addStarter() } label:{Label(tr("أضف 4 ملصقات أذكار جاهزة","Add 4 ready-to-use stickers"),systemImage:"square.stack").frame(maxWidth:.infinity)}.buttonStyle(.bordered)
                }.padding(16).background(StudioStyle.teal.opacity(0.09),in:RoundedRectangle(cornerRadius:22))
                HStack {
                    Text(tr("ملصقاتك","Your stickers")).font(.title2.bold())
                    Spacer()
                    Button {favoriteOnly.toggle()} label:{Image(systemName:favoriteOnly ? "heart.fill" : "heart")}.accessibilityLabel(tr("المفضلة","Favorites"))
                    Button(selecting ? tr("تم","Done") : tr("اختيار للحزمة","Select pack")) {selecting.toggle()}
                        .buttonStyle(.bordered)
                }
                if selecting {
                    HStack {
                        Text(tr("المحدد: \(selected.count)","Selected: \(selected.count)")).font(.caption.weight(.medium))
                        Spacer()
                        Button(tr("الكل","All")){selected = Set(visible.prefix(30).map(\.id))}
                        Button(tr("إلغاء","Clear")){selected.removeAll()}
                    }.font(.subheadline)
                }
                if visible.isEmpty {
                    ContentUnavailableView(tr("لا توجد ملصقات","No stickers yet"),systemImage:"face.smiling",description:Text(tr("أنشئ ملصقاً أو أضف مجموعة الأذكار.","Create a sticker or add the remembrance pack.")))
                } else {
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)],spacing:15){
                        ForEach(visible){ s in stickerCard(s) }
                    }
                }
                Divider()
                VStack(alignment:.leading,spacing:12) {
                    SectionTitle(title:tr("حزمة واتساب","WhatsApp pack"),detail:tr("اختر ملصقاً واحداً لإرساله دون حزمة، أو أضف حزمة إلى واتساب. سنكمل الحزمة آلياً عند الحاجة.","Choose one sticker to send without a pack, or import a pack. We complete packs automatically when needed."))
                    TextField(tr("اسم الحزمة","Pack name"),text:$title).textFieldStyle(.roundedBorder)
                    Toggle(tr("تكبير تلقائي لأقصى مساحة","Maximize sticker automatically"),isOn:$maximize).disabled(busy)
                    Toggle(tr("حد أبيض لتحسين الوضوح","White contrast outline"),isOn:$whiteOutline).disabled(busy)
                    Text(tr("ضغط ذكي تلقائي • 512 × 512 • شفافية محفوظة","Smart compression • 512 × 512 • transparent edges")).font(.caption).foregroundStyle(.secondary)
                    if busy {
                        ProgressView(value:Double(preparedCount),total:Double(max(1,totalCount)))
                        Text(tr("تجهيز \(preparedCount) من \(totalCount)","Preparing \(preparedCount) of \(totalCount)")).font(.caption).foregroundStyle(.secondary)
                    }
                    if selected.count == 1 {
                        Button {
                            singleSticker = store.stickers.first(where:{selected.contains($0.id)})
                        } label:{Label(tr("إرسال ملصق واحد","Send one sticker"),systemImage:"paperplane.fill").frame(maxWidth:.infinity).padding(10)}
                            .primaryGlass().disabled(busy)
                    }
                    if (1...2).contains(selected.count) {
                        Text(tr("الاستيراد المباشر للحزمة يضيف \(3-selected.count) من الملصقات الجاهزة تلقائياً دون حفظها في مكتبتك.","Direct pack import adds \(3-selected.count) ready-made stickers without saving them to your library.")).font(.caption).foregroundStyle(.secondary)
                    }
                    Button {send()} label:{
                        HStack { if busy {ProgressView()};Label(tr("إضافة الحزمة إلى واتساب","Add pack to WhatsApp"),systemImage:"message.fill");Text("· \(selected.count)") }.frame(maxWidth:.infinity).padding(10)
                    }.primaryGlass().disabled(busy || selected.isEmpty || title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }.padding(16).background(.secondary.opacity(0.075),in:RoundedRectangle(cornerRadius:19))
                SectionTitle(title:"iMessage",detail:tr("شارك PNG مباشرة، أو استخدم ملحق التطبيق في الرسائل.","Share a PNG directly or use the Messages app extension."))
                if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:StudioStore.appGroup) == nil {
                    Text(tr("عند التوقيع الجانبي قد لا تتوفر صلاحية App Groups؛ مشاركة PNG لا تحتاجها.","Sideload signing may remove App Groups; PNG sharing does not require them.")).font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(18)
        }.navigationTitle(tr("ملصقات","Stickers"))
        .sheet(item:$detail,onDismiss:{
            if let design = pendingEdit {pendingEdit = nil; openDesign(design)}
        }) { s in
            StickerDetail(sticker:s,store:store,edit:{
                do {pendingEdit = try store.editableSticker(s);detail = nil}
                catch {message = error.localizedDescription}
            },select:{
                if selected.count < 30 { selected.insert(s.id); selecting = true; detail = nil } else { message = tr("الحد الأقصى ٣٠ ملصقاً.","Maximum 30 stickers.") }
            })
        }
        .sheet(item:$singleSticker) { s in
            SingleStickerView(source:store.stickerImage(s),maximize:maximize,whiteOutline:whiteOutline)
        }
        .alert(tr("الملصقات","Stickers"),isPresented:Binding(get:{message != nil},set:{if !$0{message = nil}})){Button(tr("تم","OK")){message = nil}} message:{Text(message ?? "")}
    }
    private func stickerCard(_ s: StickerRecord) -> some View {
        VStack(alignment:.leading,spacing:7) {
            Button {
                if selecting {
                    if selected.contains(s.id){selected.remove(s.id)}
                    else if selected.count < 30{selected.insert(s.id)}
                } else {detail = s}
            } label:{
                ZStack(alignment:.topTrailing){
                    Checkerboard().clipShape(RoundedRectangle(cornerRadius:16))
                    if let ui = store.stickerImage(s){Image(uiImage:ui).resizable().scaledToFit().padding(5)}
                    if selecting || selected.contains(s.id) {
                        Image(systemName:selected.contains(s.id) ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(selected.contains(s.id) ? StudioStyle.teal : .secondary).padding(8)
                    } else if s.favorite == true {Image(systemName:"heart.fill").foregroundStyle(.pink).padding(8)}
                }.frame(height:145).overlay{RoundedRectangle(cornerRadius:16).strokeBorder(selected.contains(s.id) ? StudioStyle.teal : .clear,lineWidth:2)}
            }.buttonStyle(.plain)
            HStack {
                Text(s.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer()
                Menu {
                    Button {detail=s} label:{Label(tr("معاينة","Preview"),systemImage:"eye")}
                    Button {do {openDesign(try store.editableSticker(s))}catch{message=error.localizedDescription}} label:{Label(tr("تحرير الملصق","Edit sticker"),systemImage:"pencil")}
                    Button {store.toggleStickerFavorite(s)} label:{Label(tr("المفضلة","Favorite"),systemImage:"heart")}
                    ShareLink(item:store.stickerDir.appendingPathComponent(s.file)){Label(tr("مشاركة PNG","Share PNG"),systemImage:"square.and.arrow.up")}
                    Button(role:.destructive){store.removeSticker(s);selected.remove(s.id)}label:{Label(tr("حذف","Delete"),systemImage:"trash")}
                } label:{Image(systemName:"ellipsis.circle").font(.title3)}
            }
        }
    }
    private func addStarter() {
        do {
            for design in Design.dhikrSingles() {
                let record: StickerRecord
                if let existing = store.stickers.first(where:{$0.title == design.title}) {record = existing}
                else {
                    store.save(design)
                    record = try store.addSticker(ArtworkRenderer.sticker(design,store:store),title:design.title,designID:design.id)
                }
                if selected.count < 30 {selected.insert(record.id)}
            }
            selecting = true
        } catch {message = error.localizedDescription}
    }
    private func send() {
        let items=store.stickers.filter{selected.contains($0.id)}
        let packTitle=title,large=maximize,outline=whiteOutline
        busy = true;preparedCount=0;totalCount=max(3,items.count)
        Task { @MainActor in
            defer {busy = false}
            do {
                try await StickerTransfer.send(items,title:packTitle,store:store,maximize:large,whiteOutline:outline,complete:true,progress:{done,total in preparedCount=done;totalCount=total})
            } catch {message = error.localizedDescription}
        }
    }
}
struct StickerDetail: View {
    let sticker: StickerRecord
    @ObservedObject var store: StudioStore
    let edit: () -> Void
    let select: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    @State private var showSingle = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    ZStack {
                        Checkerboard().clipShape(RoundedRectangle(cornerRadius:22))
                        if let ui=store.stickerImage(sticker) { Image(uiImage:ui).resizable().scaledToFit().padding(4) }
                    }.frame(height:280)
                    Text(sticker.title).font(.title3.bold())
                    Text("iRaMzi • 512 × 512").font(.caption).foregroundStyle(.secondary)
                    Button(action:edit){Label(tr("تحرير الملصق","Edit sticker"),systemImage:"pencil").frame(maxWidth:.infinity).padding(9)}.primaryGlass()
                    Button {showSingle=true} label:{Label(tr("إرسال ملصق واحد في واتساب","Send one sticker in WhatsApp"),systemImage:"paperplane.fill").frame(maxWidth:.infinity).padding(9)}.primaryGlass()
                    ShareLink(item:store.stickerDir.appendingPathComponent(sticker.file)){Label(tr("مشاركة ملصق واحد PNG","Share one sticker PNG"),systemImage:"square.and.arrow.up").frame(maxWidth:.infinity).padding(9)}.buttonStyle(.bordered)
                    Button {
                        if let png=store.stickerImage(sticker)?.pngData() {UIPasteboard.general.setData(png,forPasteboardType:"public.png");copied=true}
                    }label:{Label(copied ? tr("تم النسخ","Copied") : tr("نسخ الصورة الشفافة","Copy transparent image"),systemImage:copied ? "checkmark" : "doc.on.doc").frame(maxWidth:.infinity).padding(8)}.buttonStyle(.bordered)
                    Button(action:select){Label(tr("اختيار لحزمة واتساب","Select for WhatsApp pack"),systemImage:"square.stack").frame(maxWidth:.infinity).padding(8)}.buttonStyle(.bordered)
                    Button {store.toggleStickerFavorite(sticker)} label:{Label(store.stickers.first(where:{$0.id == sticker.id})?.favorite == true ? tr("إزالة من المفضلة","Remove favorite") : tr("إضافة للمفضلة","Add favorite"),systemImage:"heart")}
                    if sticker.designID == nil {Text(tr("هذا ملصق محفوظ من إصدار سابق. يمكن تحريره كصورة؛ النص الأصلي غير موجود.","Older sticker: editable as an image, not as original text layers.")).font(.caption).foregroundStyle(.secondary)}
                }.padding(20)
            }.navigationTitle(tr("معاينة الملصق","Sticker preview")).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
            .sheet(isPresented:$showSingle){SingleStickerView(source:store.stickerImage(sticker))}
        }
    }
}
struct StickerExportView: View {
    let design: Design
    let store: StudioStore
    @Environment(\.dismiss) private var dismiss
    @State private var fill = 0.96
    @State private var trim = true
    @State private var preview: UIImage?
    @State private var shareURL: URL?
    @State private var message: String?
    @State private var saved: StickerRecord?
    @State private var showSingle = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    ZStack {
                        Checkerboard().clipShape(RoundedRectangle(cornerRadius:21))
                        if let preview {Image(uiImage:preview).resizable().scaledToFit()}
                    }.frame(height:260)
                    Text(tr("معاينة بالحجم النهائي 512 × 512","Final 512 × 512 preview")).font(.headline)
                    Toggle(tr("قص الفراغ الشفاف تلقائياً","Auto-trim transparent margins"),isOn:$trim).disabled(!design.transparent)
                    HStack {Text(tr("حجم الملصق","Sticker size"));Spacer();Text("\(Int(fill*100))%").monospacedDigit().foregroundStyle(.secondary)}
                    Slider(value:$fill,in:0.35...0.96,step:0.01)
                    HStack {
                        Button(tr("احتواء","Fit")){fill = 0.76}
                        Spacer()
                        Button(tr("ملء المساحة","Maximize")){fill = 0.96}
                    }.buttonStyle(.bordered)
                    Button {
                        do {
                            let output = ArtworkRenderer.sticker(design,store:store,fill:fill,trim:trim)
                            let existing = store.stickers.first(where:{$0.designID == design.id})
                            store.save(design)
                            saved = try store.addSticker(output,title:design.title,designID:design.id,replacing:existing?.id)
                            message = tr("تم حفظ الملصق. افتح قسم الملصقات لإضافته إلى واتساب.","Sticker saved. Open Stickers to add it to WhatsApp.")
                        } catch {message=error.localizedDescription}
                    }label:{Label(saved == nil ? tr("حفظ في ملصقاتي","Save to my stickers") : tr("تحديث الملصق","Update sticker"),systemImage:"checkmark.circle").frame(maxWidth:.infinity).padding(9)}.primaryGlass()
                    Button {showSingle=true} label:{Label(tr("إرسال ملصق واحد في واتساب","Send one sticker in WhatsApp"),systemImage:"paperplane.fill").frame(maxWidth:.infinity).padding(9)}.buttonStyle(.bordered).disabled(preview == nil)
                    if let shareURL {
                        ShareLink(item:shareURL){Label(tr("مشاركة PNG الآن","Share PNG now"),systemImage:"square.and.arrow.up").frame(maxWidth:.infinity).padding(9)}.buttonStyle(.bordered)
                    }
                    Text(tr("يُحافظ على الألوان والشفافية، مع تكبير المحتوى داخل 512 بكسل. تطبيقات المحادثة هي التي تحدد حجم عرضه النهائي.","Colors and alpha are retained while maximizing content within 512 px. Chat apps determine the final display size.")).font(.caption).foregroundStyle(.secondary)
                }.padding(20)
            }.navigationTitle(tr("تصدير ملصق","Sticker export")).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
            .sheet(isPresented:$showSingle){SingleStickerView(source:preview,maximize:false)}
            .task(id:"\(fill)-\(trim)") {
                try? await Task.sleep(nanoseconds:90_000_000)
                guard !Task.isCancelled else {return}
                let output = ArtworkRenderer.sticker(design,store:store,fill:fill,trim:trim)
                preview = output
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("ArabicFont-\(UUID().uuidString).png")
                do {guard let data=output.pngData() else {throw StudioError.invalidExport};try data.write(to:url);shareURL=url}
                catch {shareURL=nil;message=error.localizedDescription}
            }
            .alert(tr("الملصقات","Stickers"),isPresented:Binding(get:{message != nil},set:{if !$0{message=nil}})){Button(tr("تم","OK")){message=nil}}message:{Text(message ?? "")}
        }
    }
}


// A genuine single sticker is created using WhatsApp's own sticker creator.
// Photos is add-only; no third-party URL scheme can directly import one sticker.
struct SingleStickerView: View {
    let source: UIImage?
    var maximize = true
    var whiteOutline = false
    @Environment(\.dismiss) private var dismiss
    @State private var preview: UIImage?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    ZStack {
                        Checkerboard().clipShape(RoundedRectangle(cornerRadius:22))
                        if let preview {Image(uiImage:preview).resizable().scaledToFit().padding(6)}
                    }.frame(height:240)
                    Text(tr("ملصق واحد، بدون حزمة","One sticker, no pack")).font(.title2.bold())
                    Text(tr("احفظ الملصق في الصور ثم افتح محادثة في واتساب. من الملصقات اضغط إنشاء، واختر أحدث صورة، ثم أرسلها كملصق.","Save the sticker to Photos, then open a WhatsApp chat. In the stickers tray tap Create, choose the newest image, and send it as a sticker.")).foregroundStyle(.secondary)
                    Button {save()} label:{
                        Label(saved ? tr("تم الحفظ في الصور","Saved to Photos") : tr("حفظ الملصق في الصور","Save sticker to Photos"),systemImage:saved ? "checkmark.circle.fill" : "photo.badge.arrow.down").frame(maxWidth:.infinity).padding(10)
                    }.primaryGlass().disabled(saving || saved || preview == nil)
                    if saving {ProgressView()}
                    if saved {
                        Button {
                            Task { @MainActor in
                                guard let url=URL(string:"whatsapp://"), await UIApplication.shared.open(url) else {error=StudioError.noWhatsApp.localizedDescription;return}
                            }
                        } label:{Label(tr("فتح واتساب","Open WhatsApp"),systemImage:"message.fill").frame(maxWidth:.infinity).padding(10)}.primaryGlass()
                        Text(tr("يمكنك إضافة الملصق إلى المفضلة في واتساب بعد إرساله.","You can favorite the sticker in WhatsApp after sending it.")).font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(20)
            }
            .navigationTitle(tr("ملصق واحد","Single sticker")).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
            .onAppear {if let source {preview=StickerTransfer.preparedImage(source,maximize:maximize,whiteOutline:whiteOutline)}}
            .alert(tr("الملصقات","Stickers"),isPresented:Binding(get:{error != nil},set:{if !$0{error=nil}})){Button(tr("تم","OK")){error=nil}}message:{Text(error ?? "")}
        }
    }
    private func save() {
        guard let data=preview?.pngData() else {error=StudioError.invalidExport.localizedDescription;return}
        saving=true
        Task { @MainActor in
            defer {saving=false}
            let status=await PHPhotoLibrary.requestAuthorization(for:.addOnly)
            guard status == .authorized || status == .limited else {
                error=tr("اسمح بإضافة الصور من إعدادات الآيفون ثم أعد المحاولة.","Allow adding photos in iPhone Settings, then try again.");return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.forAsset().addResource(with:.photo,data:data,options:nil)
                }
                saved=true
            } catch let failure {error=failure.localizedDescription}
        }
    }
}
