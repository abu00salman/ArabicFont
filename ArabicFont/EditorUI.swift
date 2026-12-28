import SwiftUI
import PhotosUI
import UIKit

enum EditorTool: String, CaseIterable, Identifiable {
    case text, font, paint, badge, effects, layout, background, layers
    var id: Self { self }
    var icon: String { switch self { case .text:return "text.cursor";case .font:return "textformat";case .paint:return "paintpalette";case .badge:return "capsule.fill";case .effects:return "wand.and.stars";case .layout:return "arrow.up.left.and.arrow.down.right";case .background:return "rectangle.inset.filled";case .layers:return "square.3.layers.3d" } }
    var title:String { switch self { case .text:return tr("نص","Text");case .font:return tr("خط","Font");case .paint:return tr("ألوان","Color");case .badge:return tr("خلفية النص","Text badge");case .effects:return tr("تأثيرات","Effects");case .layout:return tr("تحويل","Transform");case .background:return tr("خلفية","Background");case .layers:return tr("طبقات","Layers") } }
}
struct EditorView: View {
    @StateObject private var session: EditorSession
    let store: StudioStore
    @ObservedObject var fonts: FontLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var tool = EditorTool.text
    @State private var chooseFont = false
    @State private var choosingEmoji = false
    @State private var choosingArtwork = false
    @State private var addingParts = false
    @State private var phraseInput = ""
    @State private var partsMode = PartsMode.words
    @State private var replacingParts = false
    @State private var export = false
    @State private var stickerExport = false
    @State private var showingMadd = false
    @State private var editingText = false
    @State private var photo: PhotosPickerItem?
    @State private var bgPhoto: PhotosPickerItem?
    @State private var message: String?
    @State private var editingTitle = false
    @State private var name = ""
    @State private var showPanel = true
    init(design:Design,store:StudioStore,fonts:FontLibrary) {
        _session = StateObject(wrappedValue:EditorSession(design,store:store)); self.store = store; self.fonts = fonts
    }
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                HStack(spacing:0) {
                    Text("\(session.design.width) × \(session.design.height)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    if let layer = session.selected { Text(layer.name).font(.caption.weight(.medium)).lineLimit(1).foregroundStyle(.secondary) }
                    Spacer()
                    if session.design.width == 512 && session.design.height == 512 {
                        Button { session.flush(); stickerExport = true } label:{Label(tr("حفظ ملصق","Save sticker"),systemImage:"face.smiling").font(.caption.weight(.semibold))}.buttonStyle(.bordered)
                    }
                    Button { showPanel.toggle() } label:{Image(systemName:showPanel ? "rectangle.bottomthird.inset.filled" : "rectangle").foregroundStyle(StudioStyle.teal)}.accessibilityLabel(tr("إظهار أو إخفاء الأدوات","Toggle tools"))
                }.padding(.horizontal,18).padding(.vertical,9)
                EditorCanvas(session:session,store:store).padding(.horizontal,14).padding(.vertical,8)
                    .frame(maxHeight:.infinity)
                if showPanel {
                    VStack(spacing:0) {
                        partsStrip
                        Divider()
                        HStack(spacing:10) {
                            Button { phraseInput="";partsMode = .words;replacingParts=false;addingParts=true } label:{Label(tr("نص","Text"),systemImage:"plus")}
                            Button { choosingEmoji=true } label:{Label(tr("إيموجي","Emoji"),systemImage:"face.smiling")}
                            Button { choosingArtwork=true } label:{Label(tr("مخطوطة","Art"),systemImage:"scribble.variable")}
                            Spacer(minLength:2)
                            Menu {
                                Button{var l=DesignLayer(kind:.shape);l.color=Ink(0xF2A328);session.add(l);tool = .paint}label:{Label(tr("شكل","Shape"),systemImage:"square.on.circle")}
                                Button { if let l=session.selected {session.addParts(PopStickerStyle.surround(l,design:session.design));tool = .paint} } label:{Label(tr("زخارف حول العنصر","Decorate around element"),systemImage:"sparkles")}.disabled(session.selected == nil)
                                Button{session.selection=nil;tool = .background}label:{Label(tr("خلفية اللوحة","Canvas background"),systemImage:"rectangle.inset.filled")}
                                Button{if let l=session.selected,l.kind == .text{phraseInput=l.text;partsMode = .words;replacingParts=true;addingParts=true}}label:{Label(tr("قسّم النص المحدد","Split selected text"),systemImage:"text.justify")}
                            }label:{Image(systemName:"ellipsis.circle")}
                        }.font(.subheadline.weight(.semibold)).buttonStyle(.borderless).padding(.horizontal,16).padding(.vertical,10)
                        Divider()
                        toolPicker
                        Divider()
                        ScrollView {
                            VStack(alignment:.leading,spacing:13) { panel }.padding(.horizontal,17).padding(.vertical,13)
                        }.frame(height:215)
                    }.background(.regularMaterial,in:UnevenRoundedRectangle(topLeadingRadius:24,topTrailingRadius:24))
                }
            }
            .background(Color(uiColor:.secondarySystemBackground))
            .navigationTitle(session.design.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button(tr("تم","Done")){session.flush();dismiss()}}
                ToolbarItemGroup(placement:.primaryAction){
                    Button {session.undo()} label:{Image(systemName:"arrow.uturn.backward")}.disabled(!session.canUndo).accessibilityLabel(tr("تراجع","Undo"))
                    Button {session.redo()} label:{Image(systemName:"arrow.uturn.forward")}.disabled(!session.canRedo).accessibilityLabel(tr("إعادة","Redo"))
                    Button {session.flush();stickerExport = true} label:{Image(systemName:"square.and.arrow.up")}.accessibilityLabel(tr("تصدير","Export"))
                    Menu {
                        Button{ name = session.design.title;editingTitle = true } label:{Label(tr("إعادة تسمية","Rename"),systemImage:"pencil")}
                        Button{ session.flush() } label:{Label(tr("حفظ الآن","Save now"),systemImage:"checkmark.circle")}
                        Button{session.selection = nil;tool = .background} label:{Label(tr("الخلفية","Background"),systemImage:"rectangle")}
                    } label:{Image(systemName:"ellipsis.circle")}
                }
            }
        }
        .sheet(isPresented:$chooseFont){ NavigationStack {FontBrowser(library:fonts,choose:{face in session.layer{$0.font = face.postScript}})} }
        .sheet(isPresented:$showingMadd) {
            if let l = session.selected {
                MaddSheet(original:l.text,fontName:l.font) { value in
                    session.layer { $0.text = value }
                    session.flush()
                }
            }
        }
        .sheet(isPresented:$editingText){ textSheet }
        .sheet(isPresented:$choosingEmoji){EmojiChooser(choose:{layer in session.add(layer);tool = layer.kind == .shape ? .paint : .effects},canvasWidth:Double(session.design.width))}
        .sheet(isPresented:$choosingArtwork){
            NavigationStack {
                StickerCatalogView(store:store,open:{d in
                    let parts=d.layers.map{old in var l=old;l.id=UUID();return l}
                    session.addParts(parts);tool = .text;choosingArtwork=false
                }).toolbar{ToolbarItem(placement:.cancellationAction){Button(tr("إغلاق","Close")){choosingArtwork=false}}}
            }
        }
        .sheet(isPresented:$addingParts){partsEditor}
        .sheet(isPresented:$export){ ExportView(design:session.design,store:store) }
        .sheet(isPresented:$stickerExport){ StickerExportView(design:session.design,store:store) }
        .onChange(of:photo){_,item in loadPhoto(item,background:false)}
        .onChange(of:bgPhoto){_,item in loadPhoto(item,background:true)}
        .onChange(of:scenePhase){_,phase in if phase != .active { session.flush() }}
        .onDisappear{session.flush()}
        .alert(tr("إعادة تسمية","Rename"),isPresented:$editingTitle){ TextField(tr("الاسم","Name"),text:$name);Button(tr("حفظ","Save")){if !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty{session.edit{$0.title = name}}};Button(tr("إلغاء","Cancel"),role:.cancel){} }
        .alert(tr("تنبيه","Notice"),isPresented:Binding(get:{message != nil},set:{if !$0{message = nil}})){Button(tr("تم","OK")){message = nil}} message:{Text(message ?? "")}
    }
    @ViewBuilder private var toolPicker: some View {
        if #available(iOS 26.0, *) {
            ScrollView(.horizontal,showsIndicators:false) { GlassEffectContainer(spacing:8) { tools } }.padding(.horizontal,10).padding(.vertical,6)
        } else { ScrollView(.horizontal,showsIndicators:false){tools}.padding(.horizontal,10).padding(.vertical,6) }
    }
    private var tools: some View {
        HStack(spacing:8) {
            ForEach(EditorTool.allCases) { t in
                Button { tool = t } label:{
                    VStack(spacing:4) { Image(systemName:t.icon).font(.system(size:19,weight:.medium));Text(t.title).font(.caption2.weight(.medium)) }
                        .frame(width:63,height:49).foregroundStyle(tool == t ? StudioStyle.teal : .secondary)
                        .studioGlass(interactive:true)
                }.buttonStyle(.plain).accessibilityAddTraits(tool == t ? .isSelected : [])
            }
        }
    }
    @ViewBuilder private var panel: some View {
        if tool == .background { backgroundPanel }
        else if tool == .layers { layersPanel }
        else if let l = session.selected {
            switch tool {
            case .text:
                if l.kind == .text {
                    Button {editingText = true} label:{ HStack{Text(l.text).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading);Image(systemName:"pencil")}.padding(12).background(.background,in:RoundedRectangle(cornerRadius:12)) }.buttonStyle(.plain)
                    HStack {
                        Button { showingMadd = true } label: {
                            Label(tr("مدّ","Stretch"),systemImage:"arrow.left.and.right").fixedSize()
                        }.buttonStyle(.borderedProminent)
                        Button(tr("تقسيم الكلمات","Split words")){phraseInput=l.text;partsMode = .words;replacingParts=true;addingParts=true}.buttonStyle(.bordered)
                        Button(tr("نمط سريع","Quick style")){tool = .badge}.buttonStyle(.bordered)
                    }
                    slider(tr("الحجم","Size"),session.binding(\.size,fallback:105),range:12...Double(session.design.width)*0.5,step:1)
                    Picker(tr("المحاذاة","Alignment"),selection:session.binding(\.alignment,fallback:.center)){ForEach(TextAlign.allCases,id:\.self){Text($0.label).tag($0)}}.pickerStyle(.segmented)
                } else if l.kind == .shape {
                    Picker(tr("الشكل","Shape"),selection:session.binding(\.shape,fallback:.rounded)){ForEach(ShapeKind.allCases,id:\.self){Label($0.label,systemImage:$0.symbol).tag($0)}}.pickerStyle(.menu)
                } else {
                    Text(l.name).font(.headline)
                    Button{removeLightBackground()}label:{Label(tr("إزالة الخلفية الفاتحة","Remove light background"),systemImage:"wand.and.stars")}.buttonStyle(.bordered)
                    PhotosPicker(selection:$photo,matching:.images){Label(tr("أضف صورة أخرى","Add another photo"),systemImage:"photo.badge.plus")}
                }
            case .font:
                if l.kind == .text {
                    Button {chooseFont = true} label:{ HStack{VStack(alignment:.leading){Text(l.text).font(StudioFont.preview(l.font,size:29)).lineLimit(2);Text(fonts.faces.first(where:{$0.id == l.font})?.display ?? l.font).font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.forward")}.padding().background(.background,in:RoundedRectangle(cornerRadius:14)) }.buttonStyle(.plain)
                    HStack {
                        Button(tr("خط الآيفون","iPhone font")){session.layer{$0.font = StudioFont.regular}}
                        Spacer()
                        Button(tr("عريض","Bold")){session.layer{$0.font = StudioFont.bold}}
                    }.buttonStyle(.bordered)
                    slider(tr("الحجم","Size"),session.binding(\.size,fallback:105),range:12...Double(session.design.width)*0.5,step:1)
                } else { Text(tr("اختر طبقة نص لتغيير الخط.","Select a text layer to change its font.")).foregroundStyle(.secondary) }
            case .paint:
                if l.kind == .photo {
                    Toggle(tr("إعادة تلوين المخطوطة","Recolor artwork"),isOn:Binding(get:{session.selected?.artworkTint ?? false},set:{v in session.layer{$0.artworkTint=v}}))
                }
                if l.kind != .photo || l.artworkTint == true {
                    colorPicker(tr("اللون","Color"),session.binding(\.color,fallback:.dark))
                    palette(session.binding(\.color,fallback:.dark))
                    Toggle(tr("تدرج لوني","Gradient"),isOn:session.binding(\.gradient,fallback:false))
                    if l.gradient { colorPicker(tr("اللون الثاني","Second color"),session.binding(\.secondary,fallback:.gold)) }
                }
                slider(tr("الشفافية","Opacity"),session.binding(\.opacity,fallback:1),range:0.05...1,step:0.01,percent:true)
            case .badge:
                if l.kind != .shape { badgePanel(l) }
                else { Text(tr("اختر نصاً أو مخطوطة لإضافة الخلفية.","Select text or artwork for a background.")).foregroundStyle(.secondary) }
            case .effects:
                colorPicker(tr("لون الحدود","Outline color"),session.binding(\.outline,fallback:.white))
                slider(tr("سماكة الحدود","Outline"),session.binding(\.outlineWidth,fallback:0),range:0...40,step:1)
                if l.kind != .photo {
                    colorPicker(tr("الحد الخارجي","Outer outline"),Binding(get:{session.selected?.outerOutline ?? .black},set:{v in session.layer{$0.outerOutline=v}}))
                    slider(tr("سماكة الحد الخارجي","Outer outline width"),Binding(get:{session.selected?.outerOutlineWidth ?? 0},set:{v in session.layer{$0.outerOutlineWidth=v}}),range:0...20,step:0.5)
                    Toggle(tr("لمعة مرحة","Glossy finish"),isOn:Binding(get:{session.selected?.gloss ?? false},set:{v in session.layer{$0.gloss=v}}))
                    if l.kind == .text {
                        Toggle(tr("حدود الإيموجي","Emoji cutout outline"),isOn:Binding(get:{session.selected?.emojiSticker ?? false},set:{v in session.layer{$0.emojiSticker=v;if v && $0.outlineWidth == 0 {$0.outlineWidth=5;$0.outline = .white}}}))
                    }
                    Button {session.addParts(PopStickerStyle.surround(l,design:session.design));tool = .paint} label:{Label(tr("زخارف حول العنصر","Decorate around element"),systemImage:"sparkles")}.buttonStyle(.borderedProminent)
                }
                colorPicker(tr("لون الظل","Shadow color"),session.binding(\.shadow,fallback:.black))
                slider(tr("الظل","Shadow blur"),session.binding(\.shadowRadius,fallback:0),range:0...60,step:1)
                slider(tr("إزاحة أفقية","Shadow X"),session.binding(\.shadowX,fallback:4),range:-50...50,step:1)
                slider(tr("إزاحة رأسية","Shadow Y"),session.binding(\.shadowY,fallback:7),range:-50...50,step:1)
            case .layout:
                slider(tr("التكبير","Scale"),session.binding(\.scale,fallback:1),range:0.1...3,step:0.01,percent:true)
                slider(tr("الدوران","Rotation"),session.binding(\.rotation,fallback:0),range:-180...180,step:1)
                slider(tr("العرض","Width"),session.binding(\.width,fallback:0.86),range:0.1...1.5,step:0.01,percent:true)
                if l.kind != .text { slider(tr("الارتفاع","Height"),session.binding(\.height,fallback:0.3),range:0.01...1.5,step:0.01,percent:true) }
                if l.kind == .text {
                    slider(tr("تباعد الحروف","Letter spacing"),session.binding(\.tracking,fallback:0),range:-5...25,step:0.5)
                    slider(tr("تباعد الأسطر","Line spacing"),session.binding(\.lineSpacing,fallback:6),range:0...70,step:1)
                }
                HStack{Button(tr("توسيط","Center")){session.layer{$0.x = 0.5;$0.y = 0.5}};Spacer();Button(tr("إعادة التحويل","Reset transform")){session.layer{$0.rotation = 0;$0.scale = 1;$0.x = 0.5;$0.y = 0.5}}}
            default: EmptyView()
            }
        } else { ContentUnavailableView(tr("اختر طبقة","Choose a layer"),systemImage:"cursorarrow.click",description:Text(tr("المس عنصراً أو أضف طبقة جديدة.","Tap an element or add a new layer."))) }
    }
    private var backgroundPanel: some View {
        VStack(alignment:.leading,spacing:12){
            Toggle(tr("خلفية شفافة","Transparent background"),isOn:session.docBinding(\.transparent))
            Text(tr("خلفيات جاهزة","Background presets")).font(.headline)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:8) {
                    Button { session.edit{$0.transparent = true;$0.backgroundImage = nil} } label:{Checkerboard().frame(width:55,height:48).clipShape(RoundedRectangle(cornerRadius:10))}.buttonStyle(.plain)
                    ForEach(Array([(Ink(0xFFF9ED),Ink(0xE5C49D)),(Ink(0x174A43),Ink(0x4B927C)),(Ink(0x1352BA),Ink(0x73B8FF)),(Ink(0x8E36B1),Ink(0xE993DF)),(Ink(0xE55724),Ink(0xFFC85B)),(Ink(0x131B2A),Ink(0x536581)),(Ink(0xF6D7D9),Ink(0xFCF4DB))].enumerated()),id:\.offset) { _, colors in
                        Button { session.edit{$0.background = colors.0;$0.background2 = colors.1;$0.backgroundGradient = true;$0.transparent = false;$0.backgroundImage = nil} } label:{
                            RoundedRectangle(cornerRadius:10).fill(LinearGradient(colors:[colors.0.color,colors.1.color],startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:55,height:48)
                        }.buttonStyle(.plain)
                    }
                }
            }
            if !session.design.transparent {
                colorPicker(tr("لون الخلفية","Background color"),session.docBinding(\.background))
                palette(session.docBinding(\.background))
                Toggle(tr("تدرج الخلفية","Background gradient"),isOn:session.docBinding(\.backgroundGradient))
                if session.design.backgroundGradient { colorPicker(tr("اللون الثاني","Second color"),session.docBinding(\.background2)) }
                HStack {
                    PhotosPicker(selection:$bgPhoto,matching:.images){Label(tr("صورة خلفية","Background photo"),systemImage:"photo")}
                    Spacer()
                    if session.design.backgroundImage != nil { Button(tr("إزالة","Remove"),role:.destructive){session.edit{$0.backgroundImage = nil}} }
                }
            }
        }
    }
    private var layersPanel: some View {
        VStack(spacing:8) {
            HStack {
                Button{session.reorder(1)} label:{Image(systemName:"arrow.up.to.line")}.accessibilityLabel(tr("للأمام","Forward"))
                Button{session.reorder(-1)} label:{Image(systemName:"arrow.down.to.line")}.accessibilityLabel(tr("للخلف","Backward"))
                Button{session.duplicate()} label:{Image(systemName:"plus.square.on.square")}.accessibilityLabel(tr("تكرار","Duplicate"))
                Spacer()
                Button(role:.destructive){session.remove()} label:{Image(systemName:"trash")}.disabled(session.selection == nil).accessibilityLabel(tr("حذف","Delete"))
            }.font(.title3).buttonStyle(.bordered)
            ForEach(session.design.layers.reversed()) { l in
                HStack(spacing:11) {
                    Button {session.selection = l.id} label:{ HStack {Image(systemName:l.kind == .text ? "textformat" : l.kind == .photo ? "photo" : "square.on.circle");Text(l.name).lineLimit(1);Spacer()} }.buttonStyle(.plain)
                    Button {session.selection = l.id;session.layer{$0.hidden.toggle()}} label:{Image(systemName:l.hidden ? "eye.slash" : "eye")}
                    Button {session.selection = l.id;session.layer{$0.locked.toggle()}} label:{Image(systemName:l.locked ? "lock.fill" : "lock.open")}
                }.padding(11).background(session.selection == l.id ? StudioStyle.teal.opacity(0.15) : .secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
            }
        }
    }
    private func slider(_ title:String,_ value: Binding<Double>,range:ClosedRange<Double>,step:Double,percent:Bool = false) -> some View {
        VStack(spacing:3) {
            HStack { Text(title).font(.subheadline.weight(.medium));Spacer();Text(percent ? "\(Int(value.wrappedValue*100))%" : String(format:"%.1f",value.wrappedValue)).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            Slider(value:value,in:range,step:step,onEditingChanged:{if $0 {session.begin()}else{session.finish()}})
        }
    }
    private func colorPicker(_ title: String,_ value:Binding<Ink>)->some View {
        ColorPicker(title,selection:Binding(get:{value.wrappedValue.color},set:{value.wrappedValue = Ink($0)}),supportsOpacity:true).font(.subheadline.weight(.medium))
    }
    private func palette(_ value:Binding<Ink>)->some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:10){
                ForEach([Ink.dark,.gold,.white,.black,Ink(0x1352BA),Ink(0x2879EA),Ink(0xF47B11),Ink(0x8E36B1),Ink(0x58962E),Ink(0xBA4C66),Ink(0xD62839),Ink(0xF5E5D1),Ink(0xCDEAE1),Ink(0xF3C547)],id:\.self){ ink in
                    Button{value.wrappedValue = ink} label:{Circle().fill(ink.color).frame(width:32,height:32).overlay{Circle().strokeBorder(.primary.opacity(0.16))}.overlay{if value.wrappedValue == ink {Image(systemName:"checkmark").font(.system(size:12,weight:.bold)).foregroundStyle(ink.r+ink.g+ink.b > 1.8 ? .black : .white)}}}.buttonStyle(.plain)
                }
            }.padding(.vertical,2)
        }
    }
    private func badgeBinding<T>(_ key:WritableKeyPath<TextBadge,T>,fallback:T) -> Binding<T> {
        Binding(get:{session.selected?.badge?[keyPath:key] ?? fallback},set:{value in session.layer { l in
            var badge = l.badge ?? TextBadge(); badge[keyPath:key] = value; l.badge = badge
        }})
    }
    private func badgePanel(_ l: DesignLayer) -> some View {
        VStack(alignment:.leading,spacing:12) {
            if l.kind == .text {
                Text(tr("أنماط سريعة","Quick styles")).font(.headline)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:9) {
                        ForEach(0..<5,id:\.self){index in
                            Button {
                                let width=Double(session.design.width)
                                session.layer{layer in PopStickerStyle.style(&layer,index:index,canvasWidth:width)}
                            } label:{
                                Text(tr("مرح","Pop")).font(.system(size:18,weight:.heavy))
                                    .foregroundStyle(.white).padding(.horizontal,17).padding(.vertical,10)
                                    .background(LinearGradient(colors:[PopStickerStyle.lights[index].color,PopStickerStyle.colors[index].color],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:17))
                                    .overlay{RoundedRectangle(cornerRadius:17).strokeBorder(.white,style:StrokeStyle(lineWidth:2,dash:[4,3]))}
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Button {session.addParts(PopStickerStyle.surround(l,design:session.design));tool = .paint} label:{Label(tr("زخارف حول الكلمة","Decorate around word"),systemImage:"sparkles")}.buttonStyle(.bordered)

                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(Array(StickerParts.colors.enumerated()),id:\.offset){_,ink in
                            Button{session.layer{layer in var b=TextBadge();b.color=ink;b.secondary=ink;layer.badge=b;layer.color = .white;layer.gradient=false;layer.outlineWidth=0;layer.outerOutlineWidth=0;layer.gloss=false;layer.shadowRadius=6}}label:{Text(tr("نص","Aa")).font(.headline).foregroundStyle(.white).padding(.horizontal,15).padding(.vertical,9).background(ink.color,in:Capsule())}.buttonStyle(.plain)
                        }
                        Button{session.layer{layer in layer.badge=nil;layer.color = .black;layer.gradient=false;layer.outline = .white;layer.outlineWidth=5;layer.outerOutlineWidth=0;layer.gloss=false}}label:{Text(tr("بدون خلفية","No fill")).font(.caption.weight(.bold)).padding(9).background(.secondary.opacity(0.1),in:Capsule())}.buttonStyle(.plain)
                    }
                }
            }
            Toggle(tr("خلفية حول العنصر","Element background"),isOn:Binding(get:{session.selected?.badge != nil},set:{ enabled in
                session.layer { layer in layer.badge = enabled ? (layer.badge ?? TextBadge()) : nil }
            }))
            if l.badge != nil {
                Picker(tr("الشكل","Shape"),selection:badgeBinding(\.shape,fallback:.capsule)) {
                    ForEach(BadgeShape.allCases,id:\.self){ Text($0.label).tag($0) }
                }.pickerStyle(.segmented)
                colorPicker(tr("لون الخلفية","Badge color"),badgeBinding(\.color,fallback:Ink(0x1352BA)))
                palette(badgeBinding(\.color,fallback:Ink(0x1352BA)))
                Toggle(tr("تدرج الخلفية","Badge gradient"),isOn:badgeBinding(\.gradient,fallback:false))
                if l.badge?.gradient == true { colorPicker(tr("اللون الثاني","Second color"),badgeBinding(\.secondary,fallback:.gold)) }
                slider(tr("حواف أفقية","Horizontal padding"),badgeBinding(\.horizontal,fallback:0.42),range:0.05...0.9,step:0.01,percent:true)
                slider(tr("حواف رأسية","Vertical padding"),badgeBinding(\.vertical,fallback:0.17),range:0.02...0.6,step:0.01,percent:true)
                if l.badge?.shape == .rounded { slider(tr("استدارة الزوايا","Corner roundness"),badgeBinding(\.roundness,fallback:0.3),range:0...0.5,step:0.01,percent:true) }
                colorPicker(tr("لون إطار الخلفية","Badge border"),badgeBinding(\.border,fallback:.white))
                slider(tr("سماكة الإطار","Border width"),badgeBinding(\.borderWidth,fallback:0),range:0...15,step:0.5)
                Toggle(tr("إطار خياطة مرسوم","Stitched border"),isOn:Binding(get:{session.selected?.badge?.stitched ?? false},set:{v in session.layer{layer in var b=layer.badge ?? TextBadge();b.stitched=v;layer.badge=b}}))
                if l.kind == .text { Button(tr("نص أبيض عريض","Bold white text")){session.layer{$0.font = StudioFont.bold;$0.color = .white;$0.gradient=false;$0.outlineWidth = 0;$0.outerOutlineWidth=0}}.buttonStyle(.bordered) }
            }
        }
    }
    private var partsStrip:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:7) {
                ForEach(session.design.layers) { l in
                    Button{
                        session.selection=l.id
                        if tool == .background || tool == .layers {tool = .text}
                    }label:{
                        Label(l.name,systemImage:l.kind == .text ? "textformat" : l.kind == .photo ? "scribble.variable":"square.on.circle")
                            .font(.caption.weight(.semibold)).lineLimit(1).padding(.horizontal,12).padding(.vertical,9)
                            .foregroundStyle(session.selection == l.id ? .white : .primary)
                            .background(session.selection == l.id ? StudioStyle.teal : .secondary.opacity(0.10),in:Capsule())
                    }.buttonStyle(.plain).accessibilityAddTraits(session.selection == l.id ? .isSelected : [])
                }
                Button{phraseInput="";partsMode = .words;replacingParts=false;addingParts=true}label:{Image(systemName:"plus.circle.fill").font(.title2)}.buttonStyle(.plain)
            }.padding(.horizontal,14).padding(.vertical,7)
        }
    }
    private var partsEditor:some View {
        NavigationStack{
            ScrollView {
                VStack(alignment:.leading,spacing:16){
                    TextEditor(text:$phraseInput).font(.title2).frame(height:110).padding(8).background(.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:14))
                    Picker(tr("تقسيم العبارة","Split phrase"),selection:$partsMode){ForEach(PartsMode.allCases){Text($0.title).tag($0)}}.pickerStyle(.segmented)
                    Text(tr("الأجزاء: \(StickerParts.components(phraseInput,mode:partsMode).count)","Parts: \(StickerParts.components(phraseInput,mode:partsMode).count)")).font(.subheadline).foregroundStyle(.secondary)
                    ArtworkCard(design:StickerParts.design(phraseInput,mode:partsMode),store:store).frame(height:220).frame(maxWidth:.infinity)
                    Button{
                        let style=replacingParts ? session.selected : nil
                        let parts=StickerParts.layers(phraseInput,mode:partsMode,style:style)
                        session.addParts(parts,replacing:replacingParts);tool = .text;addingParts=false
                    }label:{Label(replacingParts ? tr("استبدال بالأجزاء","Replace with parts") : tr("إضافة الأجزاء","Add parts"),systemImage:"checkmark.circle").frame(maxWidth:.infinity).padding(10)}.primaryGlass()
                        .disabled(StickerParts.components(phraseInput,mode:partsMode).isEmpty)
                }.padding(20)
            }.navigationTitle(tr("النص والأجزاء","Text & parts")).navigationBarTitleDisplayMode(.inline).toolbar{ToolbarItem(placement:.cancellationAction){Button(tr("إلغاء","Cancel")){addingParts=false}}}
        }
    }
    private func removeLightBackground(){
        guard let layer=session.selected,let image=store.image(layer.image)else{return}
        do{
            let data=try CalligraphyProcessing.removeLightBackground(image)
            let (name,_)=try store.importImage(data)
            session.layer{$0.image=name}
        }catch{message=error.localizedDescription}
    }
    private var textSheet: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:15){
                TextEditor(text:session.binding(\.text,fallback:""))
                    .font(StudioFont.preview(session.selected?.font ?? StudioFont.regular,size:28))
                    .scrollContentBackground(.hidden).padding(8).background(.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:16))
                    .frame(minHeight:150)
                Text(tr("التشكيل","Diacritics")).font(.headline)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:8),spacing:8){
                    ForEach(["َ","ُ","ِ","ْ","ّ","ً","ٌ","ٍ","ٰ","ـ"],id:\.self){ mark in
                        Button {session.layer{$0.text += mark}} label:{Text("◌"+mark).font(.title2).frame(maxWidth:.infinity,minHeight:42)}.buttonStyle(.bordered)
                    }
                }
                Button(tr("إزالة التشكيل","Remove diacritics")) {
                    session.layer { l in l.text = String(String.UnicodeScalarView(l.text.unicodeScalars.filter{ !((0x064B...0x065F).contains($0.value) || $0.value == 0x0670) })) }
                }.buttonStyle(.bordered)
                Spacer(minLength:0)
            }.padding(18).navigationTitle(tr("تحرير النص","Edit text")).toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){editingText = false;session.flush()}}}
        }.presentationDetents([.large])
    }
    private func loadPhoto(_ item:PhotosPickerItem?,background:Bool){
        guard let item else{return}
        Task { @MainActor in
            defer { if background {bgPhoto = nil}else{photo = nil} }
            do {
                guard let data = try await item.loadTransferable(type:Data.self) else {throw StudioError.invalidImage}
                let (file,aspect) = try store.importImage(data)
                if background {session.edit{$0.backgroundImage = file;$0.transparent = false}}
                else {session.add(.photo(file,aspect:aspect));tool = .layers}
            }catch{message = error.localizedDescription}
        }
    }
}
struct EditorCanvas: View {
    @ObservedObject var session: EditorSession
    let store: StudioStore
    @State private var drag: DesignLayer?
    @State private var magnify: Double?
    @State private var turn: Double?
    var body: some View {
        GeometryReader { geo in
            let d = session.design
            let factor = max(0.01,min(geo.size.width/d.size.width,geo.size.height/d.size.height))
            let width = d.size.width*factor,height = d.size.height*factor
            ZStack {
                if d.transparent {Checkerboard()}else{d.background.color}
                ArtworkView(design:d,store:store,selected:session.selection)
            }
            .frame(width:width,height:height).clipShape(Rectangle())
            .shadow(color:.black.opacity(0.13),radius:12,y:4)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded{ v in
                session.selection = ArtworkRenderer.hit(CGPoint(x:v.location.x/factor,y:v.location.y/factor),in:d)
            })
            .simultaneousGesture(DragGesture(minimumDistance:4).onChanged{v in
                if drag == nil {
                    let id = ArtworkRenderer.hit(CGPoint(x:v.startLocation.x/factor,y:v.startLocation.y/factor),in:d)
                    guard let layer = d.layers.first(where:{$0.id == id && !$0.locked})else{return}
                    session.selection = id;drag = layer;session.begin()
                }
                if let start = drag {session.layer({l in l.x = max(-0.25,min(1.25,start.x+v.translation.width/width));l.y = max(-0.25,min(1.25,start.y+v.translation.height/height))},history:false)}
            }.onEnded{_ in if drag != nil {drag = nil;session.finish()}})
            .simultaneousGesture(MagnifyGesture().onChanged{v in
                guard let l = session.selected,!l.locked else{return}
                if magnify == nil {magnify = l.scale;session.begin()}
                session.layer({$0.scale = max(0.1,min(4,(magnify ?? 1)*v.magnification))},history:false)
            }.onEnded{_ in magnify = nil;session.finish()})
            .simultaneousGesture(RotateGesture().onChanged{v in
                guard let l = session.selected,!l.locked else{return}
                if turn == nil {turn = l.rotation;session.begin()}
                session.layer({layer in let value = (turn ?? 0)+v.rotation.degrees;layer.rotation = (value+180).truncatingRemainder(dividingBy:360)-180},history:false)
            }.onEnded{_ in turn = nil;session.finish()})
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .environment(\.layoutDirection,.leftToRight)
            .accessibilityLabel(tr("لوحة التصميم","Design canvas"))
        }
    }
}
struct ExportView:View {
    let design:Design
    let store:StudioStore
    @Environment(\.dismiss) private var dismiss
    @State private var type = ArtworkRenderer.ExportType.png
    @State private var scale = 1.0
    @State private var transparent = false
    @State private var url:URL?
    @State private var message:String?
    @State private var stickerSheet = false
    var body:some View {
        NavigationStack{
            ScrollView{
                VStack(alignment:.leading,spacing:20){
                    ArtworkCard(design:design,store:store).frame(height:220).frame(maxWidth:.infinity)
                    SectionTitle(title:tr("تصدير التصميم","Export artwork"))
                    Picker(tr("الصيغة","Format"),selection:$type){ForEach(ArtworkRenderer.ExportType.allCases){Text($0.rawValue).tag($0)}}.pickerStyle(.segmented)
                    if type != .pdf {
                        Picker(tr("الدقة","Resolution"),selection:$scale){Text("1×").tag(1.0);Text("2×").tag(2.0);Text("3×").tag(3.0)}.pickerStyle(.segmented)
                    }
                    if type != .jpeg {Toggle(tr("خلفية شفافة","Transparent background"),isOn:$transparent)}
                    Text(type == .pdf ? tr("مستند PDF بالحجم الأصلي","PDF at original canvas size") : "\(Int(Double(design.width)*scale)) × \(Int(Double(design.height)*scale)) px").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Button {
                        do {
                            guard Double(design.width)*Double(design.height)*scale*scale <= 35_000_000 else {message = tr("اختر دقة أقل لهذا التصميم.","Choose a lower resolution for this design.");return}
                            url = try ArtworkRenderer.export(type,design:design,store:store,scale:scale,transparent:type == .jpeg ? false : transparent)
                        }catch{message = error.localizedDescription}
                    } label:{Label(tr("إنشاء الملف","Create file"),systemImage:"arrow.down.doc").frame(maxWidth:.infinity).padding(7)}.primaryGlass()
                    if let url {ShareLink(item:url){Label(tr("مشاركة أو حفظ الملف","Share or save file"),systemImage:"square.and.arrow.up").frame(maxWidth:.infinity).padding(10)}.buttonStyle(.borderedProminent)}
                    Divider()
                    SectionTitle(title:tr("حوّله إلى ملصق","Turn into a sticker"),detail:tr("PNG شفاف 512 × 512 للحزم","512 × 512 transparent PNG for sticker packs"))
                    Button { stickerSheet = true } label:{Label(tr("معاينة وتكبير وحفظ الملصق","Preview, size & save sticker"),systemImage:"face.smiling").frame(maxWidth:.infinity).padding(8)}.buttonStyle(.bordered)
                }.padding(20)
            }.navigationTitle(tr("تصدير","Export")).toolbar{ToolbarItem(placement:.confirmationAction){Button(tr("تم","Done")){dismiss()}}}
            .onAppear{transparent = design.transparent}
            .sheet(isPresented:$stickerSheet){StickerExportView(design:design,store:store)}
            .onChange(of:type){_,_ in url = nil}.onChange(of:scale){_,_ in url = nil}.onChange(of:transparent){_,_ in url = nil}
            .alert(tr("تصدير","Export"),isPresented:Binding(get:{message != nil},set:{if !$0{message = nil}})){Button(tr("تم","OK")){message = nil}} message:{Text(message ?? "")}
        }
    }
}
