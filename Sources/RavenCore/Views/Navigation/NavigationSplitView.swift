import Foundation

/// A three-column navigation container that adapts to available space.
///
/// `NavigationSplitView` mirrors SwiftUI's split view API by hosting sidebar,
/// content, and optional detail columns. Raven renders the split layout using
/// flexbox, with column visibility driven by the supplied binding.
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View, Sendable {
    @Environment(\.navigationSplitViewStyle) private var style

    private let columnVisibility: Binding<NavigationSplitViewVisibility>
    private let preferredCompactColumn: Binding<NavigationSplitViewColumn>?
    private let sidebar: Sidebar
    private let content: Content
    private let detail: Detail
    private let hasDetail: Bool

    /// Creates a split view with sidebar, content, and detail columns.
    @MainActor
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility> = .constant(.automatic),
        preferredCompactColumn: Binding<NavigationSplitViewColumn>? = nil,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.columnVisibility = columnVisibility
        self.preferredCompactColumn = preferredCompactColumn
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
        self.hasDetail = Detail.self != EmptyView.self
    }

    /// Creates a split view with sidebar and content columns only.
    @MainActor
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility> = .constant(.automatic),
        preferredCompactColumn: Binding<NavigationSplitViewColumn>? = nil,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content
    ) where Detail == EmptyView {
        self.columnVisibility = columnVisibility
        self.preferredCompactColumn = preferredCompactColumn
        self.sidebar = sidebar()
        self.content = content()
        self.detail = EmptyView()
        self.hasDetail = false
    }

    /// Creates a two-column split view with a sidebar and detail.
    @MainActor
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility> = .constant(.automatic),
        preferredCompactColumn: Binding<NavigationSplitViewColumn>? = nil,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.columnVisibility = columnVisibility
        self.preferredCompactColumn = preferredCompactColumn
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
        self.hasDetail = true
    }

    @MainActor public var body: some View {
        NavigationSplitViewContainer(
            sidebar: AnyView(sidebar),
            content: Content.self == EmptyView.self ? nil : AnyView(content),
            detail: hasDetail ? AnyView(detail) : nil,
            columnVisibility: columnVisibility,
            preferredCompactColumn: preferredCompactColumn,
            layout: style.layout
        )
    }
}

/// Controls which columns are visible in a navigation split view.
public enum NavigationSplitViewVisibility: String, CaseIterable, Hashable, Sendable {
    case automatic
    case all
    case doubleColumn
    case detailOnly
}

/// Identifies columns in a navigation split view.
public enum NavigationSplitViewColumn: String, Hashable, Sendable {
    case sidebar
    case content
    case detail
}

// MARK: - Internal Layout

public struct NavigationSplitViewLayout: Sendable {
    public let sidebarFlex: Double
    public let contentFlex: Double
    public let detailFlex: Double
    public let sidebarMinWidth: Double
    public let contentMinWidth: Double
    public let detailMinWidth: Double
    public let columnGap: Double

    public static let automatic = NavigationSplitViewLayout(
        sidebarFlex: 1.0,
        contentFlex: 1.6,
        detailFlex: 1.6,
        sidebarMinWidth: 180,
        contentMinWidth: 240,
        detailMinWidth: 260,
        columnGap: 16
    )

    public static let balanced = NavigationSplitViewLayout(
        sidebarFlex: 1.0,
        contentFlex: 1.0,
        detailFlex: 1.0,
        sidebarMinWidth: 180,
        contentMinWidth: 220,
        detailMinWidth: 220,
        columnGap: 16
    )

    public static let prominentDetail = NavigationSplitViewLayout(
        sidebarFlex: 0.9,
        contentFlex: 1.1,
        detailFlex: 2.0,
        sidebarMinWidth: 180,
        contentMinWidth: 220,
        detailMinWidth: 300,
        columnGap: 16
    )
}

/// Layout preserves stable column identities on either side of the breakpoint.
/// Hidden compact columns are not in the tab order and keep their view state.
@MainActor
struct NavigationSplitViewContainer: View, PrimitiveView, _CoordinatorRenderable {
    typealias Body = Never

    let sidebar: AnyView
    let content: AnyView?
    let detail: AnyView?
    let columnVisibility: Binding<NavigationSplitViewVisibility>
    let preferredCompactColumn: Binding<NavigationSplitViewColumn>?
    let layout: NavigationSplitViewLayout

    func toVNode() -> VNode {
        VNode.element("div", props: [
            "class": .attribute(name: "class", value: "raven-navigation-split-view"),
        ])
    }

    func _render(with context: any _RenderContext) -> VNode {
        let controller = context.persistentState { NavigationSplitController() }
        controller.renderScheduler = _RenderScheduler.current
        typealias Column = (NavigationSplitViewColumn, AnyView, Double, Double)
        var columns: [Column] = [(.sidebar, sidebar, layout.sidebarFlex, layout.sidebarMinWidth)]
        if let content { columns.append((.content, content, layout.contentFlex, layout.contentMinWidth)) }
        if let detail { columns.append((.detail, detail, layout.detailFlex, layout.detailMinWidth)) }
        let breakpoint = max(600, columns.reduce(0) { $0 + $1.3 } + layout.columnGap * Double(columns.count - 1))
        controller.availableColumns = columns.map(\.0)
        controller.preferredColumn = preferredCompactColumn
        let compact = controller.width < breakpoint
        let active = controller.activeColumn
        let expanded = columnVisibility.wrappedValue
        let activeIndex = controller.availableColumns.firstIndex(of: active) ?? 0
        let last = controller.availableColumns.last ?? .sidebar

        var children: [VNode] = []
        for (index, entry) in columns.enumerated() {
            let (column, view, flex, minimum) = entry
            let visible: Bool
            if compact {
                visible = column == active
            } else {
                switch expanded {
                case .automatic, .all: visible = true
                case .doubleColumn: visible = columns.count < 3 || index > 0
                case .detailOnly: visible = column == last
                }
            }

            let backAction: (@MainActor @Sendable () -> Void)?
            if compact && visible && activeIndex > 0 {
                backAction = { controller.back() }
            } else {
                backAction = nil
            }
            let chrome = NavigationColumnChrome(inlineTitle: column != .sidebar, back: backAction)
            let scoped = NavigationStack { view }
                .environment(\.navigationColumnChrome, chrome)
                .environment(\.navigationSplitRoute, NavigationSplitRoute(controller: controller, column: column))
            let node = context.renderChild(scoped)
            var props: [String: VProperty] = [
                "class": .attribute(name: "class", value: "raven-navigation-split-\(column.rawValue)"),
                "display": .style(name: "display", value: visible ? "block" : "none"),
                "flex": .style(name: "flex", value: compact ? "1 1 100%" : "\(flex) 1 0%"),
                "min-width": .style(name: "min-width", value: compact ? "0" : "\(minimum)px"),
                "min-height": .style(name: "min-height", value: "0"),
                "background": .style(name: "background", value: column == .sidebar && !compact ? NavigationChromeStyle.sidebar : NavigationChromeStyle.surface),
                "overflow": .style(name: "overflow", value: "auto"),
            ]
            if column != .sidebar && !compact {
                props["border-inline-start"] = .style(name: "border-inline-start", value: NavigationChromeStyle.separator)
            }
            if !visible {
                props["hidden"] = .attribute(name: "hidden", value: "")
                props["inert"] = .attribute(name: "inert", value: "")
            }
            children.append(VNode.element("div", props: props, children: [node], key: column.rawValue))
        }

        context.enqueuePostRender { controller.observeWidth() }
        var props = toVNode().props
        props["id"] = .attribute(name: "id", value: controller.elementID)
        props["data-layout"] = .attribute(name: "data-layout", value: compact ? "compact" : "expanded")
        props["display"] = .style(name: "display", value: "flex")
        props["height"] = .style(name: "height", value: "100dvh")
        props["width"] = .style(name: "width", value: "100%")
        props["overflow"] = .style(name: "overflow", value: "hidden")
        return VNode.element("div", props: props, children: children)
    }
}
