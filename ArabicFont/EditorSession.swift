import SwiftUI

@MainActor final class EditorSession: ObservableObject {
    @Published private(set) var design: Design
    @Published var selection: UUID?
    @Published private var past: [Design] = []
    @Published private var future: [Design] = []
    private let store: StudioStore
    private var gestureStart: Design?
    private var pendingSave: Task<Void,Never>?
    init(_ design: Design,store: StudioStore) { self.design = design; self.store = store; selection = design.layers.last?.id; store.save(design) }
    var selected: DesignLayer? { design.layers.first{$0.id == selection} }
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }
    private func checkpoint(_ d: Design) {
        past.append(d); if past.count > 60 { past.removeFirst() }
        future.removeAll()
    }
    func edit(_ action: (inout Design)->Void, history: Bool = true) {
        var next = design; action(&next); guard next != design else { return }
        if history && gestureStart == nil { checkpoint(design) }
        design = next; schedule()
    }
    func layer(_ action: (inout DesignLayer)->Void, history: Bool = true) {
        guard let index = design.layers.firstIndex(where:{$0.id == selection}) else { return }
        edit({action(&$0.layers[index])},history:history)
    }
    func binding<T>(_ key: WritableKeyPath<DesignLayer,T>,fallback: T) -> Binding<T> {
        Binding(get:{self.selected?[keyPath:key] ?? fallback},set:{ value in self.layer{$0[keyPath:key] = value} })
    }
    func docBinding<T>(_ key: WritableKeyPath<Design,T>) -> Binding<T> {
        Binding(get:{self.design[keyPath:key]},set:{value in self.edit{$0[keyPath:key] = value}})
    }
    func begin() { if gestureStart == nil { gestureStart = design } }
    func finish() { if let start = gestureStart, start != design { checkpoint(start) }; gestureStart = nil; flush() }
    func add(_ l: DesignLayer) { edit{$0.layers.append(l)}; selection = l.id; flush() }
    func addParts(_ parts: [DesignLayer], replacing: Bool = false) {
        guard !parts.isEmpty else {return}
        let id = selection
        edit { d in
            if replacing, let id, let index = d.layers.firstIndex(where:{$0.id == id}) {
                d.layers.replaceSubrange(index...index,with:parts)
            }else {d.layers.append(contentsOf:parts)}
        }
        selection = parts.first?.id
        flush()
    }
    func splitSelected(mode: PartsMode = .words) {
        guard let l = selected,l.kind == .text else{return}
        let parts = StickerParts.layers(l.text,mode:mode,style:l,colorful:false)
        guard parts.count > 1 else{return}
        addParts(parts,replacing:true)
    }
    func remove() { guard let id = selection else { return }; edit{$0.layers.removeAll{$0.id == id}}; selection = design.layers.last?.id }
    func duplicate() { guard var l = selected else { return }; l.id = UUID(); l.x = min(0.9,l.x+0.05); l.y = min(0.9,l.y+0.05); add(l) }
    func reorder(_ step: Int) {
        guard let index = design.layers.firstIndex(where:{$0.id == selection}) else { return }
        let dest = min(max(0,index+step),design.layers.count-1); guard dest != index else { return }
        edit { $0.layers.swapAt(index,dest) }
    }
    func undo() { guard let old = past.popLast() else { return }; future.append(design); design = old; validate(); flush() }
    func redo() { guard let next = future.popLast() else { return }; past.append(design); design = next; validate(); flush() }
    private func validate() { if !design.layers.contains(where:{$0.id == selection}) { selection = design.layers.last?.id } }
    private func schedule() {
        pendingSave?.cancel()
        pendingSave = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds:350_000_000); guard !Task.isCancelled,let self else { return }; self.store.save(self.design)
        }
    }
    func flush() { pendingSave?.cancel(); pendingSave = nil; store.save(design) }
}
