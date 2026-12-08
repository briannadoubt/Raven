import Foundation
import JavaScriptKit

/// A split route is separate from layout and from paths inside a column.
/// Narrow/wide changes never write browser history.
@MainActor
final class NavigationSplitController {
    let elementID = "raven-split-" + UUID().uuidString
    weak var renderScheduler: (any _StateChangeReceiver)?
    var preferredColumn: Binding<NavigationSplitViewColumn>?
    var availableColumns: [NavigationSplitViewColumn] = [.sidebar]

    private struct Selection {
        let value: AnyHashable?
        let target: ListLinkSelection
    }

    private struct Entry {
        var column: NavigationSplitViewColumn
        var selections: [NavigationSplitViewColumn: Selection] = [:]
    }

    private var entryID: String?
    private var entries: [String: Entry] = [:]
    private var root = Entry(column: .sidebar)
    private var fallbackColumn: NavigationSplitViewColumn = .sidebar
    private var historyObserver: UUID?
    private var resizeObserver: JSObject?
    private var resizeCallback: JSClosure?

    #if arch(wasm32)
    private(set) var width = JSObject.global.innerWidth.number ?? 1024
    #else
    private(set) var width: Double = 1024
    #endif

    var activeColumn: NavigationSplitViewColumn {
        let chosen = preferredColumn?.wrappedValue ?? entryID.flatMap { entries[$0]?.column } ?? fallbackColumn
        return availableColumns.contains(chosen) ? chosen : .sidebar
    }

    func observeWidth() {
        #if arch(wasm32)
        guard resizeObserver == nil,
              let doc = JSObject.global.document.object,
              let element = doc.getElementById?(elementID).object else { return }
        updateWidth(element.clientWidth.number)
        guard let constructor = JSObject.global.ResizeObserver.function else { return }
        let callback = JSClosure { [weak self] args in
            let measured = args.first?.object?[0].object?.contentRect.object?.width.number
            Task { @MainActor [weak self] in self?.updateWidth(measured) }
            return .undefined
        }
        let observer = constructor.new(callback)
        _ = observer.observe?(element)
        resizeCallback = callback
        resizeObserver = observer
        #endif
    }

    private func updateWidth(_ next: Double?) {
        guard let next, next > 0, next != width else { return }
        width = next
        renderScheduler?.scheduleRender()
    }

    func select(_ value: AnyHashable, previous: AnyHashable?, using target: ListLinkSelection, from origin: NavigationSplitViewColumn) {
        guard let index = availableColumns.firstIndex(of: origin), index + 1 < availableColumns.count else { return }
        let next = availableColumns[index + 1]
        var entry = entryID.flatMap { entries[$0] } ?? root
        if entry.selections[origin]?.value == value, activeColumn == next { return }

        if root.selections[origin] == nil { root.selections[origin] = Selection(value: previous, target: target) }
        for column in availableColumns.suffix(from: index + 1) {
            entry.selections.removeValue(forKey: column)
        }
        entry.column = next
        entry.selections[origin] = Selection(value: value, target: target)
        let id = UUID().uuidString
        entries[id] = entry
        entryID = id
        preferredColumn?.wrappedValue = next
        watchHistory()
        NavigationHistory.shared.pushState(
            path: NavigationHistory.shared.getCurrentLocation(),
            state: ["splitOwner": elementID, "splitEntry": id]
        )
        renderScheduler?.scheduleRender()
    }

    func back() {
        #if arch(wasm32)
        if NavigationHistory.shared.getCurrentState()?.data["splitOwner"] == elementID, entryID != nil {
            NavigationHistory.shared.back()
            return
        }
        #endif
        guard let index = availableColumns.firstIndex(of: activeColumn), index > 0 else { return }
        fallbackColumn = availableColumns[index - 1]
        entryID = nil
        preferredColumn?.wrappedValue = fallbackColumn
        renderScheduler?.scheduleRender()
    }

    private func watchHistory() {
        guard historyObserver == nil else { return }
        historyObserver = NavigationHistory.shared.addPopStateHandler { [weak self] state in
            guard let self else { return }
            let next = state.data["splitOwner"] == self.elementID ? state.data["splitEntry"] : nil
            guard next != self.entryID else { return }
            let entry = next.flatMap { self.entries[$0] } ?? self.root
            self.entryID = next
            self.fallbackColumn = entry.column
            self.preferredColumn?.wrappedValue = entry.column
            for column in self.availableColumns {
                let selection = entry.selections[column] ?? self.root.selections[column]
                selection?.target.restore(selection?.value)
            }
            self.renderScheduler?.scheduleRender()
        }
    }

    isolated deinit {
        if let historyObserver { NavigationHistory.shared.removePopStateHandler(historyObserver) }
        #if arch(wasm32)
        _ = resizeObserver?.disconnect?()
        #endif
    }
}

struct NavigationSplitRoute: Sendable {
    let controller: NavigationSplitController
    let column: NavigationSplitViewColumn

    @MainActor func select(_ value: AnyHashable, previous: AnyHashable?, using target: ListLinkSelection) {
        controller.select(value, previous: previous, using: target, from: column)
    }
}

private enum NavigationSplitRouteKey: EnvironmentKey {
    static let defaultValue: NavigationSplitRoute? = nil
}

extension EnvironmentValues {
    var navigationSplitRoute: NavigationSplitRoute? {
        get { self[NavigationSplitRouteKey.self] }
        set { self[NavigationSplitRouteKey.self] = newValue }
    }
}
