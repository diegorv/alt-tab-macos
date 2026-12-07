import XCTest

/// Pins the editing rules of the Custom App Order list: `AppOrderList`. Each test starts from a
/// list of bundle identifiers, applies the actions the sheet's buttons trigger, and asserts the
/// resulting items, selected row and button availability.
final class AppOrderListTests: XCTestCase {

    private func list(_ items: [String], selected: Int? = nil) -> AppOrderList {
        var list = AppOrderList(items: items)
        if let selected { list.select(selected) }
        return list
    }

    func testInitSelectsFirstRowOrNothing() {
        XCTAssertEqual(list(["a", "b"]).selected, 0)
        XCTAssertEqual(list([]).selected, -1)
    }

    func testAddAppendsAndSelectsNewId() {
        var l = list(["a", "b"])
        l.add("c")
        XCTAssertEqual(l.items, ["a", "b", "c"])
        XCTAssertEqual(l.selected, 2)
    }

    func testAddExistingIdSelectsItWithoutDuplicating() {
        var l = list(["a", "b", "c"])
        l.add("b")
        XCTAssertEqual(l.items, ["a", "b", "c"])
        XCTAssertEqual(l.selected, 1)
    }

    func testRemoveSelectsSameIndexOrNewLastOrNothing() {
        var l = list(["a", "b", "c"], selected: 1)
        l.removeSelected()
        XCTAssertEqual(l.items, ["a", "c"])
        XCTAssertEqual(l.selected, 1)
        l.removeSelected()
        XCTAssertEqual(l.items, ["a"])
        XCTAssertEqual(l.selected, 0)
        l.removeSelected()
        XCTAssertEqual(l.items, [])
        XCTAssertEqual(l.selected, -1)
    }

    func testMoveUpAndDownSwapAndKeepSelection() {
        var l = list(["a", "b", "c"], selected: 1)
        l.moveSelected(by: -1)
        XCTAssertEqual(l.items, ["b", "a", "c"])
        XCTAssertEqual(l.selected, 0)
        l.moveSelected(by: 1)
        l.moveSelected(by: 1)
        XCTAssertEqual(l.items, ["a", "c", "b"])
        XCTAssertEqual(l.selected, 2)
    }

    func testMoveAtBoundsIsNoOp() {
        var first = list(["a", "b"], selected: 0)
        first.moveSelected(by: -1)
        XCTAssertEqual(first.items, ["a", "b"])
        XCTAssertEqual(first.selected, 0)
        XCTAssertFalse(first.canMoveUp)
        XCTAssertTrue(first.canMoveDown)
        var last = list(["a", "b"], selected: 1)
        last.moveSelected(by: 1)
        XCTAssertEqual(last.items, ["a", "b"])
        XCTAssertEqual(last.selected, 1)
        XCTAssertTrue(last.canMoveUp)
        XCTAssertFalse(last.canMoveDown)
    }

    func testActionsNeedAValidSelection() {
        var empty = list([])
        XCTAssertFalse(empty.canRemove)
        XCTAssertFalse(empty.canMoveUp)
        XCTAssertFalse(empty.canMoveDown)
        empty.removeSelected()
        empty.moveSelected(by: 1)
        XCTAssertEqual(empty.items, [])
        var one = list(["a"])
        XCTAssertTrue(one.canRemove)
        one.select(5)
        XCTAssertEqual(one.selected, 0)
    }
}
