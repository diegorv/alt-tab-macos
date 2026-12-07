import Foundation

/// The list behind the Custom App Order sheet: bundle identifiers in the user's order, plus the
/// selected row. Pure kernel; the sheet renders it and persists `items`.
struct AppOrderList: Equatable {
    private(set) var items: [String]
    private(set) var selected: Int

    init(items: [String]) {
        self.items = items
        selected = items.isEmpty ? -1 : 0
    }

    var canRemove: Bool { items.indices.contains(selected) }
    var canMoveUp: Bool { canRemove && selected > 0 }
    var canMoveDown: Bool { canRemove && selected < items.count - 1 }

    mutating func select(_ index: Int) {
        guard items.indices.contains(index) else { return }
        selected = index
    }

    mutating func add(_ id: String) {
        if let existing = items.firstIndex(of: id) {
            selected = existing
            return
        }
        items.append(id)
        selected = items.count - 1
    }

    mutating func removeSelected() {
        guard canRemove else { return }
        items.remove(at: selected)
        selected = min(selected, items.count - 1)
    }

    mutating func moveSelected(by delta: Int) {
        let target = selected + delta
        guard canRemove, items.indices.contains(target) else { return }
        items.swapAt(selected, target)
        selected = target
    }
}
