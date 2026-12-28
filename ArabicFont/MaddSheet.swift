import SwiftUI
import UIKit

enum Kashida {
    private static let dual = Set("بتثجحخسشصضطظعغفقكلمنهيئپچگکھی")
    private static let right = dual.union(Set("اأإآٱدذرزوةؤىژ"))
    static func stretch(_ input: String, level: Int) -> String {
        let letters = Array(input.filter { $0 != "ـ" })
        var out = ""
        var gaps = [Int]()
        func base(_ i: Int) -> Character { Character(String(letters[i].unicodeScalars.first!)) }
        var start = 0
        func rendered(_ end: Int) -> String {
            var word = ""
            let middle = Double(start + end - 2) / 2
            let best = gaps.min { abs(Double($0) - middle) < abs(Double($1) - middle) }
            for j in start..<end {
                word.append(letters[j])
                if j == best { word += String(repeating:"ـ", count:max(0,min(9,level-1))) }
            }
            return word
        }
        for i in letters.indices {
            let a = base(i)
            if !right.contains(a) {
                out += rendered(i)
                out.append(letters[i])
                gaps.removeAll()
                start = i+1
            } else if dual.contains(a), i+1 < letters.count {
                let b = base(i+1)
                if right.contains(b), !(a == "ل" && "اأإآٱ".contains(b)),
                   !letters[i].unicodeScalars.contains(where: { $0.value == 0x200C }) {
                    gaps.append(i)
                }
            }
        }
        return out + rendered(letters.count)
    }
}

private final class MaddControl: NSObject, ObservableObject, UITextViewDelegate {
    weak var editor: UITextView?
    @Published var level = 1
    @Published var available = false
    private var updating = false
    func textViewDidChange(_ textView: UITextView) { refresh() }
    func textViewDidChangeSelection(_ textView: UITextView) { refresh() }
    func target() -> (NSRange,String)? {
        guard let view = editor, let text = view.text else { return nil }
        let range = view.selectedRange.length == 0 ? NSRange(location:0,length:text.utf16.count) : view.selectedRange
        guard let r = Range(range, in:text) else { return nil }
        return (range,String(text[r]))
    }
    func refresh() {
        guard !updating, let (_,s) = target() else { return }
        var run = 0
        var longest = 0
        for letter in s {
            run = letter == "ـ" ? run + 1 : 0
            longest = max(longest, run)
        }
        level = min(10, 1 + longest)
        available = level > 1 || Kashida.stretch(s,level:2) != s
    }
    func apply(_ value:Int) {
        guard let view = editor, view.markedTextRange == nil, let (range,s) = target() else { return }
        updating = true
        let replacement = Kashida.stretch(s,level:value)
        let selection = NSRange(location:range.location,length:replacement.utf16.count)
        view.textStorage.replaceCharacters(in:range,with:replacement)
        view.selectedRange = selection
        view.scrollRangeToVisible(selection)
        level = value
        updating = false
    }
}

private struct MaddInput: UIViewRepresentable {
    let control: MaddControl
    let original: String
    let fontName: String
    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
        v.backgroundColor = .clear
        v.textColor = .white
        v.tintColor = .systemOrange
        v.font = StudioFont.ui(fontName,size:36)
        v.textAlignment = .center
        v.text = original
        v.overrideUserInterfaceStyle = .dark
        v.textContainerInset = UIEdgeInsets(top:24,left:8,bottom:24,right:8)
        v.selectedRange = NSRange(location:0,length:original.utf16.count)
        control.editor = v
        v.delegate = control
        DispatchQueue.main.async { v.becomeFirstResponder(); control.refresh() }
        return v
    }
    func updateUIView(_ view:UITextView, context:Context) {}
}

struct MaddSheet: View {
    let original: String
    let fontName: String
    let save: (String) -> Void
    @StateObject private var control = MaddControl()
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing:16) {
            HStack {
                Button { dismiss() } label: { Image(systemName:"xmark").frame(width:44,height:44).background(.thinMaterial,in:Circle()) }
                    .accessibilityLabel(tr("إلغاء","Cancel"))
                Spacer()
                Label(tr("المدّ","Kashida"),systemImage:"arrow.left.and.right").font(.headline)
                Spacer()
                Button {
                    if let text = control.editor?.text, text != original { save(text) }
                    dismiss()
                } label: { Image(systemName:"checkmark").bold().frame(width:44,height:44).background(Color.orange,in:Circle()).foregroundStyle(.black) }
                    .accessibilityLabel(tr("تم","Done"))
            }
            MaddInput(control:control,original:original,fontName:fontName)
            Text(control.available ? tr("حدّد كلمة أو جزءًا منها، أو اترك المؤشر لمدّ النص كاملًا.","Select letters or words. A caret targets all text.") : tr("حدّد حرفين متصلين على الأقل للمدّ.","Select at least two joining letters."))
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack {
                Text(tr("المدّ","Length"))
                Slider(value:Binding(get:{Double(control.level)},set:{control.apply(Int($0.rounded()))}),in:1...10,step:1)
                    .tint(.orange).disabled(!control.available).accessibilityLabel(tr("طول المدّ","Length"))
                Text(control.level.formatted()).monospacedDigit().foregroundStyle(.orange).frame(width:28)
            }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:22))
        }.padding().background(Color(white:0.09).ignoresSafeArea()).preferredColorScheme(.dark)
    }
}
