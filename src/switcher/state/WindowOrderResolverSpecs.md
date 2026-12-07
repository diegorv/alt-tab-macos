# WindowOrderResolver — Specs

> **Line coverage:** `WindowOrderResolver.swift` 96% · _refreshed 2026-05-27 by `/coverage-explore`_

## Summary

`WindowOrderResolver.isOrderedBefore` decides the order windows appear in the switcher. It's the
comparator behind `Windows.sort`, extracted as a pure kernel: the caller precomputes each window's
ordering facts once (`OrderWindow` — a window's `WindowState` + its `ApplicationState` + the
query-derived search rank) and the kernel compares two of them; the sort-mode knobs (`searchActive`,
`windowlessAtEnd`, `hiddenAtEnd`, `minimizedAtEnd`, `sortType`, `appRanks`) are labeled parameters with defaults,
hoisted once per sort by the caller and captured by the comparator closure. Besides testability,
precomputing `OrderWindow`s let the sort drop from O(n log n) `Search` calls to O(n) (facts are
snapshotted once).

Decision order:
1. **Search active** → matched windows first; then higher relevance; then `lastFocusOrder`.
2. **Show-at-the-end buckets** → windows whose type is set to "show at the end" (windowless / hidden /
   minimized) sink below the rest.
3. **Sort type** → `recentlyFocused` (lowest `lastFocusOrder`), `recentlyCreated` (highest
   `creationOrder`), `alphabetical` (app name, then title; `localizedStandardCompare`), `space`
   (all-spaces windows first, then lowest space index, then windows with no space index, then
   alphabetical), or `customAppOrder` (lowest position of the app in the user's list; unlisted apps
   last).
4. **Tiebreak** → `lastFocusOrder` (for the alphabetical/space/customAppOrder paths).

## Behavior & edge cases

- Buckets only separate when the relevant "show at the end" preference is set *and* the two windows
  differ on that trait; otherwise ordering falls through to the sort type.
- `recentlyFocused`/`recentlyCreated` return directly (no alphabetical tiebreak); the `lastFocusOrder`
  tiebreak applies to the alphabetical/space/customAppOrder paths.
- `customAppOrder`: apps are matched by exact bundle identifier against `appRanks`; an app with no
  bundle identifier counts as unlisted; an identifier listed twice ranks at its first position. Windows
  of the same app, and windows of unlisted apps, sort by `lastFocusOrder`. Search and the buckets still
  decide first, and the other sort types ignore `appRanks`.
- `space`: windows on all spaces sort ahead of space-bound ones; windows with no space index sort after
  indexed ones; ties within a space fall back to alphabetical, then `lastFocusOrder`.
- Equal facts → not ordered before each other (strict weak ordering, required by `Array.sort`).

## One window per app

The stored `mainWindow` preference now means “show one window per app”; its persisted enum index is unchanged.
Only windows which passed the active filters are representative candidates. Selection order is exact current
attention, the still-eligible representative already shown in this switcher session, the app's last confirmed
attention, cached AX mainness as a cold-start fallback, then MRU with creation order and id as deterministic
tiebreaks. Current attention may replace the session choice; discovery and grouping churn may not.

## Test scenarios

Mirrors `WindowOrderResolverTests.swift` 1:1.

### A. Search ranking
- **testSearchMatchedSortsBeforeUnmatched** — matched windows precede unmatched.
- **testSearchHigherRelevanceSortsFirst** — higher relevance first.
- **testSearchEqualRelevanceTiebreaksByLastFocusOrder** — equal relevance → `lastFocusOrder`.

### B. Show-at-the-end buckets
- **testWindowlessPushedToEndWhenConfigured** — a windowless row sinks below a real window.
- **testRealWindowBeforeWindowlessWhenConfigured** — the real window comes first.
- **testWindowlessNotSeparatedWhenFlagOff** — with the bucket off, the sort type decides instead.
- **testHiddenPushedToEndWhenConfigured** — hidden-app windows sink when configured.
- **testMinimizedPushedToEndWhenConfigured** — minimized windows sink when configured.

### C. Recently focused
- **testRecentlyFocusedLowerOrderFirst** — lowest `lastFocusOrder` first.

### D. Recently created
- **testRecentlyCreatedHigherCreationOrderFirst** — highest `creationOrder` first.

### E. Alphabetical
- **testAlphabeticalByAppName** — by app name.
- **testAlphabeticalTitleBreaksTieWithinSameApp** — same app → by window title.
- **testAlphabeticalTiebreaksByLastFocusOrder** — identical app+title → `lastFocusOrder`.

### F. Space
- **testSpaceAllSpacesWindowsFirst** — all-spaces windows precede space-bound ones (a on all spaces).
- **testSpaceLowerSpaceIndexFirst** — lower space index first.
- **testSpaceTiebreaksByAppName** — same space → alphabetical.
- **testSpaceBothOnAllSpacesTiebreaksByAppName** — both on all spaces → no space-index ordering; fall through to alphabetical.
- **testSpaceOnlyBOnAllSpacesSortsBFirst** — mirror of `testSpaceAllSpacesWindowsFirst`: only b on all spaces → b sorts first (pins comparator symmetry).
- **testSpaceWindowWithoutSpaceIndexSortsLast** — a window with no space index sorts after an indexed one, whatever their names (comparing it alphabetically against indexed windows was not transitive).

### G. Tiebreak / symmetry
- **testEqualWindowsAreNotOrderedBeforeEachOther** — equal facts are not ordered before each other.

### H. Custom app order
- **testCustomAppOrderFollowsListOrder** — windows of listed apps follow the list, whatever their `lastFocusOrder`.
- **testCustomAppOrderListedAppBeforeUnlistedApp** — a listed app precedes an unlisted one and one with no bundle identifier.
- **testCustomAppOrderSameRankFallsBackToLastFocusOrder** — windows of the same app, and windows of unlisted apps, sort by `lastFocusOrder`, not by app name or title.
- **testCustomAppOrderRepeatedIdKeepsFirstPosition** — a bundle identifier listed twice ranks at its first position.
- **testCustomAppOrderBucketsDecideBeforeList** — with minimized windows shown at the end, a minimized window of a listed app sorts after a window of an unlisted app.
- **testCustomAppRanksIgnoredByOtherOrders** — the other sort types ignore `appRanks`.
