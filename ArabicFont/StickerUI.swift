import SwiftUI
import UIKit

struct StickerLibrary: View {
    @ObservedObject var store: StudioStore
    let create: () -> Void
    let openDesign: (Design) -> Void
    @State private var selected: Set<UUID> = []
    @State private var pack = WhatsAppPackState()
    @State private var packLoaded = false
    @State private var managingPack = false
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

    private var packRecords: [StickerRecord] {pack.members.compactMap{id in store.stickers.first{$0.id == id}}}
    private var pendingCount: Int {Set(packRecords.map(\.id)).union(selected).count}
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
                    Button(selecting ? tr("تم","Done") : tr("اختيار للإضافة","Select to add")) {selecting.toggle()}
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
                    SectionTitle(title:tr("حزمتي في واتساب","My WhatsApp pack"),detail:tr("حزمة واحدة محفوظة. اختر ملصقاً جديداً ثم أعد إرسال الحزمة نفسها.","One saved pack. Select a new sticker, then resend the same pack."))
                    TextField(tr("اسم الحزمة","Pack name"),text:$pack.title).textFieldStyle(.roundedBorder).disabled(busy || pack.openedWhatsApp)
                    HStack {
                        Label(tr("في الحزمة: \(packRecords.count) من 30","In pack: \(packRecords.count) / 30"),systemImage:"square.stack.fill").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button(tr("إدارة","Manage")){managingPack=true}.buttonStyle(.bordered).disabled(packRecords.isEmpty || busy)
                    }
                    Toggle(tr("تكبير تلقائي لأقصى مساحة","Maximize sticker automatically"),isOn:$maximize).disabled(busy)
                    Toggle(tr("حد أبيض لتحسين الوضوح","White contrast outline"),isOn:$whiteOutline).disabled(busy)
                    Text(tr("ضغط ذكي تلقائي • 512 × 512 • شفافية محفوظة","Smart compression • 512 × 512 • transparent edges")).font(.caption).foregroundStyle(.secondary)
                    if (1...2).contains(pendingCount) {
                        Text(tr("واتساب يشترط 3 ملصقات عند الاستيراد الأول؛ سنكملها مؤقتاً بملصقات جاهزة.","WhatsApp requires 3 stickers for import; ready-made stickers fill the gap temporarily.")).font(.caption).foregroundStyle(.secondary)
                    }
                    if pendingCount > 30 {
                        Text(tr("الحزمة ممتلئة؛ احذف منها ملصقات قبل الإضافة.","Pack is full; remove stickers before adding.")).font(.caption).foregroundStyle(.orange)
                    }
                    if busy {
                        ProgressView(value:Double(preparedCount),total:Double(max(1,totalCount)))
                        Text(tr("تجهيز \(preparedCount) من \(totalCount)","Preparing \(preparedCount) of \(totalCount)")).font(.caption).foregroundStyle(.secondary)
                    }
                    Button {send()} label:{
                        HStack {
                            if busy {ProgressView()}
                            Label(pack.openedWhatsApp ? tr("تحديث الحزمة في واتساب","Update pack in WhatsApp") : tr("إضافة الحزمة إلى واتساب","Add pack to WhatsApp"),systemImage:pack.openedWhatsApp ? "arrow.clockwise" : "message.fill")
                            Text("· \(pendingCount)")
                        }.frame(maxWidth:.infinity).padding(10)
                    }.primaryGlass().disabled(busy || !packLoaded || pendingCount == 0 || pendingCount > 30 || pack.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    if pack.openedWhatsApp {
                        Button {
                            Task { @MainActor in
                                guard let link=URL(string:"whatsapp://"),await UIApplication.shared.open(link) else {message=StudioError.noWhatsApp.localizedDescription;return}
                            }
                        } label:{Label(tr("فتح واتساب","Open WhatsApp"),systemImage:"arrow.up.forward.app").frame(maxWidth:.infinity).padding(5)}.buttonStyle(.bordered)
                        Text(tr("نرسل الحزمة بنفس المعرّف. إذا أنشأ واتساب نسخة جديدة بدلاً من تحديثها، احذف النسخة القديمة من واتساب.","The same pack ID is reused. If WhatsApp creates a new copy instead of updating, remove the old copy in WhatsApp.")).font(.caption).foregroundStyle(.secondary)
                    }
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
        .onAppear {
            if !packLoaded {pack=WhatsAppPackState.load(from:store.root);packLoaded=true}
        }
        .sheet(isPresented:$managingPack) {
            NavigationStack {
                List {
                    ForEach(packRecords) { item in
                        HStack {
                            if let image=store.stickerImage(item){Image(uiImage:image).resizable().scaledToFit().frame(width:48,height:48)}
                            Text(item.title)
                            Spacer()
                            Button(role:.destructive) {
                                var next=pack;next.members.removeAll{$0==item.id}
                                do {try next.save(to:store.root);pack=next;selected.remove(item.id)}catch{message=error.localizedDescription}
                            } label:{Image(systemName:"minus.circle.fill")}.buttonStyle(.borderless)
                        }
                    }
                }.navigationTitle(tr("إدارة الحزمة","Manage pack"))
                .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){managingPack=false}}}
            }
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
                if pack.members.contains(s.id) {Image(systemName:"checkmark.seal.fill").font(.caption).foregroundStyle(StudioStyle.teal).accessibilityLabel(tr("ضمن الحزمة","In pack"))}
                Text(s.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer()
                Menu {
                    Button {selected.insert(s.id);selecting=true;send()} label:{Label(tr("إضافة وتحديث الحزمة","Add & update pack"),systemImage:"message.fill")}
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
        guard !busy && packLoaded else {return}
        var next=pack
        do {
            try next.merge(store.stickers.filter{selected.contains($0.id)}.map(\.id),available:Set(store.stickers.map(\.id)))
            guard !next.members.isEmpty else {throw StudioError.stickerCount}
            let items=next.members.compactMap{id in store.stickers.first{$0.id==id}}
            // Persist as draft before preparing or opening WhatsApp.
            try next.save(to:store.root)
            pack=next
            let large=maximize,outline=whiteOutline, snapshot=next
            busy = true;preparedCount=0;totalCount=max(3,items.count)
            Task { @MainActor in
                defer {busy = false}
                do {
                    try await StickerTransfer.send(items,title:snapshot.title,store:store,maximize:large,whiteOutline:outline,complete:true,identifier:snapshot.identifier,stableTray:true,progress:{done,total in preparedCount=done;totalCount=total})
                    var handedOff=snapshot;handedOff.openedWhatsApp=true
                    try handedOff.save(to:store.root);pack=handedOff;selected.subtract(snapshot.members)
                } catch {message=error.localizedDescription}
            }
        } catch {message=error.localizedDescription}
    }
}
struct StickerDetail: View {
    let sticker: StickerRecord
    @ObservedObject var store: StudioStore
    let edit: () -> Void
    let select: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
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
                    ShareLink(item:store.stickerDir.appendingPathComponent(sticker.file)){Label(tr("مشاركة ملصق واحد PNG","Share one sticker PNG"),systemImage:"square.and.arrow.up").frame(maxWidth:.infinity).padding(9)}.buttonStyle(.bordered)
                    Button {
                        if let png=store.stickerImage(sticker)?.pngData() {UIPasteboard.general.setData(png,forPasteboardType:"public.png");copied=true}
                    }label:{Label(copied ? tr("تم النسخ","Copied") : tr("نسخ الصورة الشفافة","Copy transparent image"),systemImage:copied ? "checkmark" : "doc.on.doc").frame(maxWidth:.infinity).padding(8)}.buttonStyle(.bordered)
                    Button(action:select){Label(tr("اختيار للإضافة وتحديث حزمة واتساب","Select to update WhatsApp pack"),systemImage:"square.stack").frame(maxWidth:.infinity).padding(8)}.buttonStyle(.bordered)
                    Button {store.toggleStickerFavorite(sticker)} label:{Label(store.stickers.first(where:{$0.id == sticker.id})?.favorite == true ? tr("إزالة من المفضلة","Remove favorite") : tr("إضافة للمفضلة","Add favorite"),systemImage:"heart")}
                    if sticker.designID == nil {Text(tr("هذا ملصق محفوظ من إصدار سابق. يمكن تحريره كصورة؛ النص الأصلي غير موجود.","Older sticker: editable as an image, not as original text layers.")).font(.caption).foregroundStyle(.secondary)}
                }.padding(20)
            }.navigationTitle(tr("معاينة الملصق","Sticker preview")).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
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
                    if let shareURL {
                        ShareLink(item:shareURL){Label(tr("مشاركة PNG الآن","Share PNG now"),systemImage:"square.and.arrow.up").frame(maxWidth:.infinity).padding(9)}.buttonStyle(.bordered)
                    }
                    Text(tr("يُحافظ على الألوان والشفافية، مع تكبير المحتوى داخل 512 بكسل. تطبيقات المحادثة هي التي تحدد حجم عرضه النهائي.","Colors and alpha are retained while maximizing content within 512 px. Chat apps determine the final display size.")).font(.caption).foregroundStyle(.secondary)
                }.padding(20)
            }.navigationTitle(tr("تصدير ملصق","Sticker export")).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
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
