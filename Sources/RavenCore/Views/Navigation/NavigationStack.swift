import Foundation

/// A view that manages a navigation stack for presenting a hierarchy of views.
///
/// `NavigationStack` is a modern replacement for `NavigationView` that provides
/// type-safe, programmatic navigation using `NavigationPath` or data-driven navigation
/// with type-erased data arrays.
///
/// ## Overview
///
/// `NavigationStack` can be used in two main ways:
///
/// 1. **Path-based navigation** with `NavigationPath`:
/// ```swift
/// @State private var path = NavigationPath()
///
/// var body: some View {
///     NavigationStack(path: $path) {
///         VStack {
///             NavigationLink("View Details", value: item)
///         }
///         .navigationDestination(for: Item.self) { item in
///             ItemDetailView(item: item)
///         }
///     }
/// }
/// ```
///
/// 2. **Data-driven navigation** with an array:
/// ```swift
/// @State private var selectedItems: [Item] = []
///
/// var body: some View {
///     NavigationStack(path: $selectedItems) {
///         List(items) { item in
///             NavigationLink(item.name, value: item)
///         }
///         .navigationDestination(for: Item.self) { item in
///             ItemDetailView(item: item)
///         }
///     }
/// }
/// ```
///
/// 3. **Internal state** (navigation managed by environment):
/// ```swift
/// NavigationStack {
///     VStack {
///         NavigationLink("Show Details", destination: DetailView())
///     }
/// }
/// ```
///
/// ## Navigation Destinations
///
/// Use the `.navigationDestination(for:destination:)` modifier to specify how
/// to present data of a specific type:
///
/// ```swift
/// NavigationStack(path: $path) {
///     List(items) { item in
///         NavigationLink(item.name, value: item)
///     }
///     .navigationDestination(for: Item.self) { item in
///         ItemDetailView(item: item)
///     }
/// }
/// ```
///
/// For Phase 4, `NavigationStack` implements a simple in-memory navigation stack
/// with basic navigation UI. Future phases will integrate with the browser's
/// HTML5 History API for proper URL-based navigation and browser back/forward support.
@MainActor
public struct NavigationStack<Data: Sendable, Root: View>: View, PrimitiveView {
    public typealias Body = Never

    /// Binding to a NavigationPath for type-erased navigation
    private let pathBinding: Binding<NavigationPath>?

    /// Binding to a data array for type-driven navigation
    private let typedPath: TypedNavigationPath?

    /// The root view to display
    private let root: Root
    @Environment(\.navigationColumnChrome) private var columnChrome


    // MARK: - Initializers

    /// Creates a navigation stack with a `NavigationPath` binding.
    ///
    /// Use this initializer when you want to manage navigation with a `NavigationPath`.
    ///
    /// - Parameters:
    ///   - path: A binding to a `NavigationPath` that controls the navigation stack.
    ///   - root: A view builder that creates the root view.
    @MainActor
    public init(
        path: Binding<NavigationPath>,
        @ViewBuilder root: () -> Root
    ) where Data == Never {
        self.pathBinding = path
        self.typedPath = nil
        self.root = root()
    }

    /// Creates a navigation stack with internal state management.
    ///
    /// Use this initializer when you don't need programmatic control over the navigation stack.
    /// The navigation state is managed internally by the environment.
    ///
    /// - Parameter root: A view builder that creates the root view.
    @MainActor
    public init(
        @ViewBuilder root: () -> Root
    ) where Data == Never {
        self.pathBinding = nil
        self.typedPath = nil
        self.root = root()
    }

    /// Creates a navigation stack with a data array binding.
    ///
    /// Use this initializer for data-driven navigation where each item in the
    /// array represents a level in the navigation stack.
    ///
    /// - Parameters:
    ///   - path: A binding to an array of data that controls the navigation stack.
    ///   - root: A view builder that creates the root view.
    @MainActor
    public init(
        path: Binding<[Data]>,
        @ViewBuilder root: () -> Root
    ) where Data: Hashable {
        self.pathBinding = nil
        self.typedPath = TypedNavigationPath(path)
        self.root = root()
    }

    // MARK: - VNode Conversion

    /// Converts this NavigationStack to a virtual DOM node.
    ///
    /// For Phase 4, this renders as a container div with:
    /// - Navigation bar with back button (when stack depth > 1)
    /// - Content area displaying the current view
    ///
    /// - Returns: A VNode representation of this navigation stack.
    @MainActor
    public func toVNode() -> VNode {
        // Create navigation bar
        let navBar = createNavigationBar()

        // Create content area
        let contentArea = createContentArea()

        // Create the main navigation container
        var props: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-stack")
        ]

        // Add ARIA attributes for navigation landmark
        props["role"] = .attribute(name: "role", value: "navigation")
        props["aria-label"] = .attribute(name: "aria-label", value: "Main navigation")

        return VNode.element(
            "nav",
            props: props,
            children: [navBar, contentArea]
        )
    }

    /// Creates the navigation bar VNode.
    ///
    /// This includes a back button that appears when there are items in the stack.
    ///
    /// - Returns: A VNode for the navigation bar.
    @MainActor
    private func createNavigationBar() -> VNode {
        let props: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-bar")
        ]

        // Create back button
        let backButton = createBackButton()

        // Create title area
        let titleProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-title")
        ]
        let titleArea = VNode.element("div", props: titleProps)

        return VNode.element(
            "header",
            props: props,
            children: [backButton, titleArea]
        )
    }

    /// Creates the back button VNode.
    ///
    /// - Returns: A VNode for the back button.
    @MainActor
    private func createBackButton() -> VNode {
        let handlerID = UUID()

        var props: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-back-button"),
            "onClick": .eventHandler(event: "click", handlerID: handlerID),
            "aria-label": .attribute(name: "aria-label", value: "Back")
        ]

        // Add data attribute to identify this as a back button
        props["data-navigation-action"] = .attribute(name: "data-navigation-action", value: "back")

        let backText = VNode.text("← Back")

        return VNode.element(
            "button",
            props: props,
            children: [backText]
        )
    }

    /// Creates the content area VNode.
    ///
    /// This is where the current navigation view content is displayed.
    ///
    /// - Returns: A VNode for the content area.
    @MainActor
    private func createContentArea() -> VNode {
        var props: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-content")
        ]

        // Add ARIA attributes for main landmark
        props["role"] = .attribute(name: "role", value: "main")

        // The content will be rendered by the rendering system
        return VNode.element(
            "main",
            props: props,
            children: []
        )
    }
}

// MARK: - CoordinatorRenderable

extension NavigationStack: _CoordinatorRenderable {
    @MainActor
    private func renderTypedPath(
        _ values: [any Hashable & Sendable],
        controller: NavigationStackController,
        context: any _RenderContext
    ) -> VNode {
        controller.viewStack.removeAll()
        controller.pathStack.removeAll()
        controller.clearRenderState(clearDestinations: true)

        // Keep the root and the common route prefix mounted. Rebuild each destination
        // with the current registration so it sees the parent's current inputs.
        var route: [AnyHashable] = []
        func renderPage(_ page: any View) -> VNode {
            context.renderKeyedChildren([(AnyHashable(route), page)])[0]
        }

        var pages = [renderPage(root)]
        for value in values {
            guard let destination = controller.resolveDestination(for: value) else {
                controller.reportMissingDestination(for: value)
                break
            }
            controller.viewStack.append(destination)
            controller.pathStack.append(nil)
            controller.clearRenderState(clearDestinations: false)
            route.append(AnyHashable(value))
            pages.append(renderPage(destination))
        }

        let lastIndex = pages.count - 1
        return VNode.fragment(children: pages.enumerated().map { index, page in
            VNode(
                type: .element(tag: "div"),
                props: ["display": .style(name: "display", value: index == lastIndex ? "contents" : "none")],
                children: [page],
                key: page.key
            )
        })
    }

    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        // 1. Get or create a persistent NavigationStackController for this position
        let controller = context.persistentState(create: { NavigationStackController() })

        // Capture the render scheduler so the controller can trigger re-renders
        controller.renderScheduler = _RenderScheduler.current

        // Set up browser popstate listener for back/forward integration
        if typedPath == nil { controller.setupPopstateListenerIfNeeded() }

        // Clear transient state from the previous render pass; these are
        // re-populated by modifier children during this render.
        let isAtRoot = controller.viewStack.isEmpty
        controller.clearRenderState(clearDestinations: isAtRoot)

        // 2. Save the outer NavigationStackController (supports nesting) and
        //    install this controller as current so children can find it.
        let previousController = NavigationStackController._current
        if let previousController { previousController.hasNestedStack = true }
        NavigationStackController._current = controller

        controller.typedPath = typedPath

        // 3. Sync with external pathBinding if provided.
        if let pathBinding = pathBinding {
            controller.externalPathBinding = pathBinding

            // Treat the binding as source-of-truth for pushed destinations.
            // (NavigationPath stores only pushed views, not the root.)
            let externalViews = pathBinding.wrappedValue.allDestinations
            controller.viewStack = externalViews

            // Path-based URLs are only tracked for value-based navigation; for view-based
            // pushes driven by the binding, we default to nil paths.
            controller.pathStack = Array(repeating: nil, count: externalViews.count)

            // Ensure per-level stacks are sized correctly for the current depth.
            while controller.titleStack.count < controller.viewStack.count + 1 {
                controller.titleStack.append("")
            }
            while controller.titleStack.count > controller.viewStack.count + 1 {
                controller.titleStack.removeLast()
            }
            while controller.displayModeStack.count < controller.viewStack.count + 1 {
                controller.displayModeStack.append(.large)
            }
            while controller.displayModeStack.count > controller.viewStack.count + 1 {
                controller.displayModeStack.removeLast()
            }
            while controller.navBarHiddenStack.count < controller.viewStack.count + 1 {
                controller.navBarHiddenStack.append(false)
            }
            while controller.navBarHiddenStack.count > controller.viewStack.count + 1 {
                controller.navBarHiddenStack.removeLast()
            }
        } else {
            controller.externalPathBinding = nil
        }

        // 4. Render visible content.
        //
        // Important: when a view is pushed, the root content is no longer in the view hierarchy
        // in SwiftUI, so root-scoped modifiers like `.searchable` should not leak into sub-pages.
        // Raven persists `navigationDestination` registrations across pushes, so we only re-render
        // root content when it is actually visible.
        let contentNode: VNode
        if let typedPath {
            if previousController == nil, columnChrome == nil {
                controller.reconcileTypedHistory(typedPath)
            }
            contentNode = renderTypedPath(typedPath.values, controller: controller, context: context)
        } else if let topView = controller.viewStack.last {
            contentNode = context.renderChild(topView)
        } else {
            // Root is visible: this triggers `navigationDestination`, toolbar, searchable, title,
            // and display mode registrations.
            let rootNode = context.renderChild(root)
            // Handle deep linking on initial load (after destinations are registered)
            controller.handleDeepLink()
            contentNode = rootNode
        }

        let contentChildren: [VNode]
        if case .fragment = contentNode.type {
            contentChildren = contentNode.children
        } else {
            contentChildren = [contentNode]
        }

        let navBar = NavigationChrome.render(
            controller: controller,
            column: columnChrome,
            context: context
        )

        // Content area
        let contentProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-content"),
            "role": .attribute(name: "role", value: "main"),
            "flex": .style(name: "flex", value: "1"),
            "overflow": .style(name: "overflow", value: "auto"),
        ]
        let contentArea = VNode.element("main", props: contentProps, children: contentChildren)

        // 8. Restore the previous controller for nesting support
        NavigationStackController._current = previousController

        // 9. Return flex column container with nav bar + content
        let containerProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-stack"),
            "role": .attribute(name: "role", value: "navigation"),
            "aria-label": .attribute(name: "aria-label", value: "Main navigation"),
            "display": .style(name: "display", value: "flex"),
            "flex-direction": .style(name: "flex-direction", value: "column"),
            "height": .style(name: "height", value: "100%"),
        ]
        if columnChrome != nil, controller.hasNestedStack, navBar.children.isEmpty {
            return contentNode
        }
        return VNode.element("nav", props: containerProps, children: [navBar, contentArea])
    }
}

// MARK: - Navigation Destination Modifier

/// A type-erased wrapper for navigation destination information.
///
/// This internal type stores the destination view and data type information
/// for use by the navigation system.
@MainActor
internal struct NavigationDestinationInfo {
    /// The type of data this destination handles
    let dataType: Any.Type

    /// Optional URL path pattern for this destination (e.g. "/products/:id").
    /// When set, navigating to this destination updates the browser URL.
    let path: String?

    /// A closure that creates the destination view for given data
    let makeDestination: @MainActor (Any) -> AnyView
}

/// Environment key for storing navigation destinations.
private struct NavigationDestinationsKey: EnvironmentKey {
    static let defaultValue: [NavigationDestinationInfo] = []
}

extension EnvironmentValues {
    /// The list of registered navigation destinations.
    internal var navigationDestinations: [NavigationDestinationInfo] {
        get { self[NavigationDestinationsKey.self] }
        set { self[NavigationDestinationsKey.self] = newValue }
    }
}

/// A wrapper view that applies a navigation destination modifier.
///
/// This view registers a navigation destination with the current
/// `NavigationStackController` during the render pass, then renders its content.
/// By conforming to `_CoordinatorRenderable` and `PrimitiveView`, the render
/// coordinator calls `_render(with:)` directly, giving us a chance to register
/// the destination before rendering child content.
@MainActor
internal struct NavigationDestinationView<Content: View>: View, PrimitiveView, _CoordinatorRenderable {
    typealias Body = Never

    let content: Content
    let info: NavigationDestinationInfo

    @MainActor
    func _render(with context: any _RenderContext) -> VNode {
        // Register this destination with the current NavigationStackController.
        // During the NavigationStack's render pass, _current is set to the
        // enclosing stack's controller, so destinations are collected there.
        if let controller = NavigationStackController._current {
            controller.destinations.append(info)
        }

        // Render the wrapped content normally — the destination registration
        // is a side effect and doesn't affect the visual tree.
        return context.renderChild(content)
    }

    @MainActor
    func toVNode() -> VNode {
        // Fallback for non-coordinator rendering paths.
        // Register with current controller if available.
        if let controller = NavigationStackController._current {
            controller.destinations.append(info)
        }
        return AnyView(content).toVNode()
    }
}

extension View {
    /// Registers a destination view for a specific data type.
    ///
    /// Use this modifier to specify how data of a particular type should be
    /// presented when navigating within a `NavigationStack`.
    ///
    /// ## Parameters
    ///
    /// - data: The type of data this destination handles
    /// - destination: A closure that creates the destination view for the given data
    ///
    /// ## Example
    ///
    /// ```swift
    /// NavigationStack(path: $path) {
    ///     List(items) { item in
    ///         NavigationLink(item.name, value: item)
    ///     }
    ///     .navigationDestination(for: Item.self) { item in
    ///         ItemDetailView(item: item)
    ///     }
    /// }
    /// ```
    ///
    /// For Phase 4, this modifier registers the destination view in the environment
    /// for the navigation system to use when navigating to data of the specified type.
    ///
    /// - Returns: A view with the navigation destination registered.
    @MainActor
    public func navigationDestination<D: Sendable, C: View>(
        for data: D.Type,
        @ViewBuilder destination: @escaping @MainActor (D) -> C
    ) -> some View {
        let info = NavigationDestinationInfo(
            dataType: D.self,
            path: nil,
            makeDestination: { anyData in
                if let typedData = anyData as? D {
                    return AnyView(destination(typedData))
                }
                return AnyView(EmptyView())
            }
        )
        return NavigationDestinationView(content: self, info: info)
    }

    /// Registers a destination view for a specific data type with a URL path pattern.
    ///
    /// When a `NavigationLink` triggers navigation for data of the specified type,
    /// the browser URL is updated to match the given path pattern.
    ///
    /// ## Path Patterns
    ///
    /// Use `:paramName` segments for dynamic values:
    /// - `/items/:id` — matches `/items/42`, `/items/abc`
    /// - `/users/:userId/posts/:postId` — matches `/users/1/posts/5`
    ///
    /// ## Example
    ///
    /// ```swift
    /// NavigationStack {
    ///     List(items) { item in
    ///         NavigationLink(item.name, value: item.id)
    ///     }
    ///     .navigationDestination(for: Int.self, path: "/items/:id") { id in
    ///         ItemDetailView(id: id)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - data: The type of data this destination handles.
    ///   - path: A URL path pattern (e.g. "/items/:id").
    ///   - destination: A closure that creates the destination view for the given data.
    /// - Returns: A view with the navigation destination registered.
    @MainActor
    public func navigationDestination<D: Sendable, C: View>(
        for data: D.Type,
        path: String,
        @ViewBuilder destination: @escaping @MainActor (D) -> C
    ) -> some View {
        let info = NavigationDestinationInfo(
            dataType: D.self,
            path: path,
            makeDestination: { anyData in
                if let typedData = anyData as? D {
                    return AnyView(destination(typedData))
                }
                return AnyView(EmptyView())
            }
        )
        return NavigationDestinationView(content: self, info: info)
    }
}

// MARK: - Navigation Stack Environment

/// Environment key for navigation path state in NavigationStack.
private struct NavigationStackPathKey: EnvironmentKey {
    static let defaultValue: NavigationPath = NavigationPath()
}

extension EnvironmentValues {
    /// The current navigation path in the NavigationStack.
    ///
    /// This is used internally by NavigationLink and navigationDestination
    /// to manage the navigation state.
    internal var navigationStackPath: NavigationPath {
        get { self[NavigationStackPathKey.self] }
        set { self[NavigationStackPathKey.self] = newValue }
    }
}
