import SwiftUI
import UIKit

struct StickerLibrary:View {
    @ObservedObject var store:StudioStore
    let create:()->Void
    @State private var selected:Set<UUID> = []
    @State private var title = "iRaMzi Stickers"
    @State private var message:String?
    @State private var busy = false
    @State private var shareFile:URL?
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                VStack(alignment:.leading,spacing:9){
                    SectionTitle(title:tr("ملصقات بتوقيعك","Stickers with your signature"),detail:tr("صمّم نصوصاً شفافة وأنشئ حزمة واتساب.","Design transparent text and create a WhatsApp pack."))
                    Button(action:create){Label(tr("ملصق جديد","New sticker"),systemImage:"plus").frame(maxWidth:.infinity).padding(10)}.primaryGlass()
                }.padding(18).background(StudioStyle.teal.opacity(0.09),in:RoundedRectangle(cornerRadius:22))
                if store.stickers.isEmpty {
                    ContentUnavailableView(tr("لا توجد ملصقات","No stickers yet"),systemImage:"face.smiling",description:Text(tr("أنشئ ملصقاً أو صدّر تصميماً من المحرر.","Create a sticker or export a design from the editor.")))
                } else {
                    HStack {
                        Text(tr("اختر الملصقات للحزمة","Select stickers for a pack")).font(.headline)
                        Spacer()
                        Button(tr("الكل","All")){selected = Set(store.stickers.prefix(30).map(\.id))}
                        Button(tr("إلغاء","Clear")){selected.removeAll()}
                    }.font(.subheadline)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:12){
                        ForEach(store.stickers){ s in
                            VStack(alignment:.leading,spacing:5) {
                                Button {
                                    if selected.contains(s.id){selected.remove(s.id)}
                                    else if selected.count < 30{selected.insert(s.id)}
                                }label:{
                                    ZStack(alignment:.topTrailing){
                                        Checkerboard().frame(height:110).clipShape(RoundedRectangle(cornerRadius:14))
                                        if let ui = store.stickerImage(s){Image(uiImage:ui).resizable().scaledToFit().padding(6)}
                                        Image(systemName:selected.contains(s.id) ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(selected.contains(s.id) ? StudioStyle.teal : .secondary).padding(6)
                                    }.frame(height:110).overlay{RoundedRectangle(cornerRadius:14).strokeBorder(selected.contains(s.id) ? StudioStyle.teal : .clear,lineWidth:2)}
                                }.buttonStyle(.plain)
                                HStack{
                                    Text(s.title).font(.caption).lineLimit(1)
                                    Spacer()
                                    Menu{
                                        ShareLink(item:store.stickerDir.appendingPathComponent(s.file)){Label(tr("مشاركة PNG","Share PNG"),systemImage:"square.and.arrow.up")}
                                        Button(role:.destructive){store.removeSticker(s);selected.remove(s.id)}label:{Label(tr("حذف","Delete"),systemImage:"trash")}
                                    }label:{Image(systemName:"ellipsis").font(.caption)}
                                }
                            }
                        }
                    }
                    Divider()
                    SectionTitle(title:tr("حزمة واتساب","WhatsApp pack"),detail:tr("اختر من 3 إلى 30 ملصقاً ثابتاً","Select 3–30 static stickers"))
                    TextField(tr("اسم الحزمة","Pack name"),text:$title).textFieldStyle(.roundedBorder)
                    Button {
                        busy = true
                        Task { @MainActor in
                            defer {busy = false}
                            do {try await StickerTransfer.send(store.stickers.filter{selected.contains($0.id)},title:title,store:store)}
                            catch{message = error.localizedDescription}
                        }
                    } label:{
                        HStack { if busy {ProgressView()};Label(tr("إرسال إلى واتساب","Add to WhatsApp"),systemImage:"message.fill");Text("• \(selected.count)") }.frame(maxWidth:.infinity).padding(10)
                    }.primaryGlass().disabled(!(3...30).contains(selected.count) || title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || busy)
                    Divider()
                    SectionTitle(title:"iMessage",detail:tr("استخدم ملحق الملصقات من قائمة التطبيقات في الرسائل، أو شارك PNG.","Open the sticker extension from the Messages app drawer, or share a PNG."))
                    if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:StudioStore.appGroup) == nil {
                        Text(tr("الملحق يحتاج توقيعاً صالحاً يدعم App Groups للوصول إلى الملصقات المخصصة.","The extension needs valid App Groups signing to access custom stickers.")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }.padding(18)
        }.navigationTitle(tr("ملصقات","Stickers"))
        .alert(tr("الملصقات","Stickers"),isPresented:Binding(get:{message != nil},set:{if !$0{message = nil}})){Button(tr("تم","OK")){message = nil}} message:{Text(message ?? "")}
    }
}
