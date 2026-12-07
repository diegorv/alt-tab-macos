import Cocoa

/// Edits the app list of the Custom App Order window order. The list is global: every shortcut set
/// to that order shares it.
class CustomAppOrderSheet: SheetWindow {
    private static let title = WindowOrderPreference.customAppOrder.localizedString
    private static let help = String(format: NSLocalizedString("Windows of these apps come first, in this order. Other apps follow, most recently focused first. Every shortcut set to %@ uses this list.", comment: "%@ is the name of a window order, e.g. Custom App Order"), title)
    private static let listHeight = CGFloat(280)
    private static let rowHeight = CGFloat(56)
    private static let iconSize = CGFloat(40)

    /// Pre-build search index for the open-button. See `SettingsSearchIndex.sheetSearchableStrings`.
    static let searchableStrings: [String] = [title, help]

    private var list = AppOrderList(items: [])
    /// Resolved once per bundle identifier, so rebuilding the rows after a move doesn't flash placeholders.
    private var displayInfo = [String: AppDisplayInfo]()
    private var rowsStack: NSStackView!
    private var rows = [SidebarListRow]()
    private var addRemoveButtons: NSSegmentedControl!
    private var moveButtons: NSSegmentedControl!

    override func makeContentView() -> NSView {
        let view = NSStackView(views: [TableGroupView.makeText(Self.title, bold: true), makeHelp(), makeList(), makeButtons()])
        view.orientation = .vertical
        view.alignment = .leading
        view.spacing = TableGroupView.padding
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(equalToConstant: SheetWindow.width).isActive = true
        return view
    }

    /// Call before each open: the sheet is reused until Settings closes, and importing settings can
    /// replace the list in between.
    func reload() {
        list = AppOrderList(items: Preferences.customAppOrder)
        refresh()
    }

    private func makeHelp() -> NSView {
        let help = NSTextField(wrappingLabelWithString: Self.help)
        help.font = NSFont.systemFont(ofSize: 12)
        help.textColor = .secondaryLabelColor
        help.isSelectable = false
        help.preferredMaxLayoutWidth = SheetWindow.width
        return help
    }

    private func makeList() -> NSView {
        let section = SidebarListContainer()
        let rowsList = makeSidebarRowsList()
        rowsStack = rowsList.rows
        section.addSubview(rowsList.scrollView)
        NSLayoutConstraint.activate([
            section.widthAnchor.constraint(equalToConstant: SheetWindow.width),
            section.heightAnchor.constraint(equalToConstant: Self.listHeight),
            rowsList.scrollView.topAnchor.constraint(equalTo: section.topAnchor),
            rowsList.scrollView.leadingAnchor.constraint(equalTo: section.leadingAnchor),
            rowsList.scrollView.trailingAnchor.constraint(equalTo: section.trailingAnchor),
            rowsList.scrollView.bottomAnchor.constraint(equalTo: section.bottomAnchor),
        ])
        return section
    }

    private func makeButtons() -> NSView {
        addRemoveButtons = makeSegments([NSImage.fromSymbol(.plus, pointSize: 11), NSImage.fromSymbol(.minus, pointSize: 11)], #selector(addRemoveClicked(_:)))
        moveButtons = makeSegments(["chevron.up", "chevron.down"].map { NSImage(systemSymbolName: $0, accessibilityDescription: nil)! }, #selector(moveClicked(_:)))
        let row = NSStackView(views: [addRemoveButtons, moveButtons])
        row.orientation = .horizontal
        row.spacing = TableGroupView.padding
        return row
    }

    private func makeSegments(_ images: [NSImage], _ action: Selector) -> NSSegmentedControl {
        let segments = NSSegmentedControl(images: images, trackingMode: .momentary, target: self, action: action)
        segments.segmentStyle = .rounded
        images.indices.forEach { segments.setWidth(28, forSegment: $0) }
        return segments
    }

    @objc private func addRemoveClicked(_ sender: NSSegmentedControl) {
        let segment = sender.selectedSegment
        sender.selectedSegment = -1
        guard segment == 0 else { return apply { $0.removeSelected() } }
        AppPickerMenu.show(near: sender, excluding: Set(list.items)) { [weak self] id in self?.apply { $0.add(id) } }
    }

    @objc private func moveClicked(_ sender: NSSegmentedControl) {
        let delta = sender.selectedSegment == 0 ? -1 : 1
        sender.selectedSegment = -1
        apply { $0.moveSelected(by: delta) }
    }

    private func apply(_ action: (inout AppOrderList) -> Void) {
        let previousItems = list.items
        action(&list)
        if list.items != previousItems {
            Preferences.set("customAppOrder", Preferences.jsonEncode(list.items))
        }
        refresh()
    }

    /// Selecting only restyles the rows: rebuilding them here would remove the row whose click is being handled.
    private func select(_ index: Int) {
        list.select(index)
        rows.enumerated().forEach { $1.setSelected($0 == list.selected) }
        refreshButtons()
    }

    private func refresh() {
        rebuildRows()
        refreshButtons()
    }

    private func refreshButtons() {
        addRemoveButtons.setEnabled(list.canRemove, forSegment: 1)
        moveButtons.setEnabled(list.canMoveUp, forSegment: 0)
        moveButtons.setEnabled(list.canMoveDown, forSegment: 1)
    }

    private func rebuildRows() {
        rowsStack.arrangedSubviews.forEach {
            rowsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        rows = list.items.indices.map { makeRow($0) }
        rows.enumerated().forEach { index, row in
            if index > 0 { addSeparator() }
            rowsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true
            row.heightAnchor.constraint(equalToConstant: Self.rowHeight).isActive = true
        }
        scrollToSelectedRow()
    }

    /// Rebuilt rows have a zero frame until laid out, which is the bottom of the unflipped rows stack,
    /// so scrolling before layout jumps there. On the first open the scroll view itself has no frame
    /// yet either, hence laying out the whole sheet rather than the list.
    private func scrollToSelectedRow() {
        guard list.canRemove else { return }
        contentView?.layoutSubtreeIfNeeded()
        rows[list.selected].scrollToVisible(rows[list.selected].bounds)
    }

    private func addSeparator() {
        let separator = sidebarSeparatorView()
        rowsStack.addArrangedSubview(separator)
        separator.leadingAnchor.constraint(equalTo: rowsStack.leadingAnchor, constant: TableGroupView.padding).isActive = true
        separator.trailingAnchor.constraint(equalTo: rowsStack.trailingAnchor, constant: -TableGroupView.padding).isActive = true
        separator.heightAnchor.constraint(equalToConstant: TableGroupView.borderWidth).isActive = true
    }

    private func makeRow(_ index: Int) -> SidebarListRow {
        let row = SidebarListRow()
        let bundleId = list.items[index]
        applyContent(row, bundleId)
        row.setSelected(index == list.selected)
        row.onClick = { [weak self] _, _ in self?.select(index) }
        return row
    }

    private func applyContent(_ row: SidebarListRow, _ bundleId: String) {
        if let info = displayInfo[bundleId] { return show(info, in: row, bundleId) }
        show(AppDisplayInfo(name: bundleId, icon: AppDisplayInfo.genericIcon), in: row, bundleId)
        // `AppDisplayInfo.resolve` can enumerate the Applications folders, so it stays off the main thread.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let info = AppDisplayInfo.resolve(bundleId: bundleId)
            DispatchQueue.main.async { self?.resolved(info, bundleId) }
        }
    }

    private func resolved(_ info: AppDisplayInfo, _ bundleId: String) {
        displayInfo[bundleId] = info
        guard let index = list.items.firstIndex(of: bundleId), index < rows.count else { return }
        show(info, in: rows[index], bundleId)
    }

    private func show(_ info: AppDisplayInfo, in row: SidebarListRow, _ bundleId: String) {
        row.setIcon(info.icon, size: Self.iconSize)
        row.setContent(info.name, bundleId)
    }
}
