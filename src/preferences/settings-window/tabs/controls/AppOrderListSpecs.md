# AppOrderList — Specs

## Summary

`AppOrderList` holds the bundle identifiers of the Custom App Order window order, in the user's
order, plus the selected row. The Custom App Order sheet applies its button actions to it, renders
`items`, and persists them. It's a pure kernel so the editing rules can be tested without AppKit.

## Behavior & edge cases

- A new list selects its first row, or nothing (`-1`) when empty.
- `select` ignores an index outside the list.
- `add` appends the identifier and selects it; an identifier already in the list is only selected,
  so the list never holds duplicates through the UI.
- `removeSelected` keeps the selection at the same index, moves it to the new last row when the last
  row was removed, and clears it when the list becomes empty.
- `moveSelected(by:)` swaps the selected row with its neighbor and keeps it selected; moving past
  either end does nothing.
- `canRemove` / `canMoveUp` / `canMoveDown` are false without a selection, and at the matching end
  of the list.

## Test scenarios

Mirrors `AppOrderListTests.swift` 1:1.

- **testInitSelectsFirstRowOrNothing** — first row selected, or nothing for an empty list.
- **testAddAppendsAndSelectsNewId** — a new identifier goes last and is selected.
- **testAddExistingIdSelectsItWithoutDuplicating** — adding a listed identifier selects its row.
- **testRemoveSelectsSameIndexOrNewLastOrNothing** — selection after removing a middle, last and only row.
- **testMoveUpAndDownSwapAndKeepSelection** — moving swaps neighbors and follows the moved row.
- **testMoveAtBoundsIsNoOp** — moving the first row up or the last row down changes nothing.
- **testActionsNeedAValidSelection** — an empty list allows no action; an out-of-range `select` is ignored.
