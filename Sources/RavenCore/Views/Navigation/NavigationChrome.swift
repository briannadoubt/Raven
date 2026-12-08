import Foundation

/// Shared navigation surface and metrics. Applications can theme these via
/// CSS custom properties without redefining layout or routing.
enum NavigationChromeStyle {
    static let surface = "var(--raven-navigation-surface, var(--raven-surface, #fff))"
    static let sidebar = "var(--raven-navigation-sidebar, var(--raven-surface-grouped, #f2f2f7))"
    static let separator = "1px solid var(--raven-border, #d1d1d6)"
    static let targetHeight = "var(--raven-navigation-target-height, var(--raven-control-min-size, 44px))"
}

struct NavigationColumnChrome: Sendable {
    var inlineTitle: Bool
    var back: (@MainActor @Sendable () -> Void)?
}

private enum NavigationColumnChromeKey: EnvironmentKey {
    static let defaultValue: NavigationColumnChrome? = nil
}

extension EnvironmentValues {
    var navigationColumnChrome: NavigationColumnChrome? {
        get { self[NavigationColumnChromeKey.self] }
        set { self[NavigationColumnChromeKey.self] = newValue }
    }
}

@MainActor
enum NavigationChrome {
    private static func actionTarget(_ node: VNode, modal: Bool = false) -> VNode {
        guard case .element("button") = node.type else { return node }
        var props = node.props
        if modal {
            props["data-raven-modal-action"] = .attribute(name: "data-raven-modal-action", value: "true")
            props["padding-inline"] = .style(name: "padding-inline", value: "var(--raven-navigation-action-padding, 8px)")
            props["border-radius"] = .style(name: "border-radius", value: "var(--raven-navigation-action-radius, 0px)")
        }
        props["min-height"] = .style(name: "min-height", value: NavigationChromeStyle.targetHeight)
        props["min-width"] = .style(name: "min-width", value: NavigationChromeStyle.targetHeight)
        return VNode(id: node.id, type: node.type, props: props, children: node.children, key: node.key)
    }

    static func render(
        controller: NavigationStackController,
        column: NavigationColumnChrome?,
        context: any _RenderContext
    ) -> VNode {
        func isAutomaticToolbarSpacer(_ item: ToolbarItemInfo) -> Bool {
            guard item.placement == .automatic else { return false }
            guard let property = item.node.props["data-raven-toolbar-spacer"] else { return false }
            if case .attribute(name: _, value: let value) = property {
                return value == "true"
            }
            return false
        }

        // 7. Build the navigation bar with 3-section layout
        //
        // Compact bar:
        // ┌─────────────────────────────────────────────┐
        // │ [< Back + Leading]  [Title/Principal]  [Trailing] │
        // └─────────────────────────────────────────────┘
        //
        // Large title mode adds:
        // ├─────────────────────────────────────────────┤
        // │  Large Title Text                           │
        // ├─────────────────────────────────────────────┤
        // │  [Search Bar]  (optional)                   │
        // └─────────────────────────────────────────────┘

        let displayMode = controller.currentDisplayMode
        let isLargeTitle = (displayMode == .large || displayMode == .automatic) && column?.inlineTitle != true
        let hasBack = controller.canGoBack || column?.back != nil
        let hasVisibleChrome = !controller.isNavBarHidden && (
            column == nil || !controller.currentTitle.isEmpty || !controller.toolbarItems.isEmpty ||
            controller.searchBarInfo != nil || hasBack
        )
        let tintColor = controller.toolbarTintColor ?? "var(--raven-accent, #007AFF)"

        var navBarSections: [VNode] = []

        // Skip nav bar entirely if hidden
        if hasVisibleChrome {

            // --- Compact bar row ---
            var compactBarChildren: [VNode] = []

            // Leading section: back button + leading toolbar items
            var leadingChildren: [VNode] = []

            if hasBack {
                let backHandlerID = context.registerClickHandler { [weak controller] in
                    if controller?.canGoBack == true { controller?.pop() }
                    else { column?.back?() }
                }
                let backButtonProps: [String: VProperty] = [
                    "class": .attribute(name: "class", value: "raven-navigation-back-button"),
                    "onClick": .eventHandler(event: "click", handlerID: backHandlerID),
                    "aria-label": .attribute(name: "aria-label", value: "Back"),
                    "type": .attribute(name: "type", value: "button"),
                    "min-height": .style(name: "min-height", value: NavigationChromeStyle.targetHeight),
                    "border": .style(name: "border", value: "none"),
                    "background": .style(name: "background", value: "transparent"),
                    "cursor": .style(name: "cursor", value: "pointer"),
                    "color": .style(name: "color", value: tintColor),
                    "font-size": .style(name: "font-size", value: "16px"),
                    "padding": .style(name: "padding", value: "4px 8px"),
                ]
                leadingChildren.append(VNode.element(
                    "button",
                    props: backButtonProps,
                    children: [VNode.text("\u{2190} Back")]
                ))
            }

            // Add leading toolbar items
            for item in controller.toolbarItems
                where item.placement == .navigationBarLeading || item.placement == .cancellationAction {
                leadingChildren.append(actionTarget(item.node, modal: item.placement == .cancellationAction))
            }

            let leadingSection = VNode.element(
                "div",
                props: [
                    "class": .attribute(name: "class", value: "raven-nav-leading"),
                    "display": .style(name: "display", value: "flex"),
                    "align-items": .style(name: "align-items", value: "center"),
                    "gap": .style(name: "gap", value: "4px"),
                    "flex-shrink": .style(name: "flex-shrink", value: "0"),
                ],
                children: leadingChildren
            )
            compactBarChildren.append(leadingSection)

            // Principal section: title or principal toolbar item
            var principalContent: VNode
            let principalItem = controller.toolbarItems.first(where: { $0.placement == .principal })
            let automaticSpacerNodes = controller.toolbarItems
                .filter { isAutomaticToolbarSpacer($0) }
                .map(\.node)
            if let principalItem = principalItem {
                principalContent = principalItem.node
            } else if !automaticSpacerNodes.isEmpty {
                principalContent = VNode.element(
                    "div",
                    props: [
                        "display": .style(name: "display", value: "flex"),
                        "align-items": .style(name: "align-items", value: "center"),
                        "width": .style(name: "width", value: "100%"),
                    ],
                    children: automaticSpacerNodes
                )
            } else if isLargeTitle {
                // In large title mode, the compact bar principal is empty (title goes in large row)
                principalContent = VNode.element("span", props: [:], children: [])
            } else {
                // Inline mode: show title in the compact bar center
                principalContent = VNode.element(
                    "span",
                    props: [
                        "class": .attribute(name: "class", value: "raven-navigation-title"),
                        "font-weight": .style(name: "font-weight", value: "600"),
                        "font-size": .style(name: "font-size", value: "var(--raven-type-title, 17px)"),
                        "white-space": .style(name: "white-space", value: "nowrap"),
                        "overflow": .style(name: "overflow", value: "hidden"),
                        "text-overflow": .style(name: "text-overflow", value: "ellipsis"),
                        "color": .style(name: "color", value: "var(--raven-foreground, #000000)"),
                    ],
                    children: [VNode.text(controller.currentTitle)]
                )
            }

            let principalSection = VNode.element(
                "div",
                props: [
                    "class": .attribute(name: "class", value: "raven-nav-principal"),
                    "display": .style(name: "display", value: "flex"),
                    "align-items": .style(name: "align-items", value: "center"),
                    "justify-content": .style(name: "justify-content", value: "center"),
                    "flex": .style(name: "flex", value: "1"),
                    "min-width": .style(name: "min-width", value: "0"),
                    "text-align": .style(name: "text-align", value: "center"),
                ],
                children: [principalContent]
            )
            compactBarChildren.append(principalSection)

            // Trailing section: trailing toolbar items + non-spacer automatic items
            var trailingChildren: [VNode] = []
            for item in controller.toolbarItems
                where item.placement == .navigationBarTrailing || item.placement == .confirmationAction
                    || (item.placement == .automatic && !isAutomaticToolbarSpacer(item)) {
                trailingChildren.append(actionTarget(item.node, modal: item.placement == .confirmationAction))
            }

            let trailingSection = VNode.element(
                "div",
                props: [
                    "class": .attribute(name: "class", value: "raven-nav-trailing"),
                    "display": .style(name: "display", value: "flex"),
                    "align-items": .style(name: "align-items", value: "center"),
                    "gap": .style(name: "gap", value: "4px"),
                    "flex-shrink": .style(name: "flex-shrink", value: "0"),
                    "justify-content": .style(name: "justify-content", value: "flex-end"),
                ],
                children: trailingChildren
            )
            compactBarChildren.append(trailingSection)

            let bgColor = controller.toolbarBackground ?? NavigationChromeStyle.surface

            let compactBarProps: [String: VProperty] = [
                "class": .attribute(name: "class", value: "raven-navigation-bar-compact"),
                "display": .style(name: "display", value: "flex"),
                "flex-direction": .style(name: "flex-direction", value: "row"),
                "align-items": .style(name: "align-items", value: "center"),
                "padding": .style(name: "padding", value: "0 var(--raven-navigation-gutter, var(--raven-space-4, 16px))"),
                "min-height": .style(name: "min-height", value: NavigationChromeStyle.targetHeight),
                "background-color": .style(name: "background-color", value: bgColor),
            ]
            navBarSections.append(VNode.element("div", props: compactBarProps, children: compactBarChildren))

            // --- Large title row (only in large mode) ---
            if isLargeTitle && !controller.currentTitle.isEmpty {
                let largeTitleProps: [String: VProperty] = [
                    "class": .attribute(name: "class", value: "raven-navigation-large-title"),
                    "font-weight": .style(name: "font-weight", value: "700"),
                    "font-size": .style(name: "font-size", value: "var(--raven-navigation-large-title-size, var(--raven-type-large-title, 30px))"),
                    "padding": .style(name: "padding", value: "0 var(--raven-navigation-gutter, var(--raven-space-4, 16px)) 8px"),
                    "color": .style(name: "color", value: "var(--raven-foreground, #000000)"),
                    "background-color": .style(name: "background-color", value: bgColor),
                ]
                navBarSections.append(VNode.element(
                    "div",
                    props: largeTitleProps,
                    children: [VNode.text(controller.currentTitle)]
                ))
            }

            // --- Search bar row (optional) ---
            if let searchInfo = controller.searchBarInfo {
                let searchRowProps: [String: VProperty] = [
                    "class": .attribute(name: "class", value: "raven-navigation-search"),
                    "background-color": .style(name: "background-color", value: bgColor),
                    "padding": .style(name: "padding", value: "0 0 4px"),
                ]
                navBarSections.append(VNode.element(
                    "div",
                    props: searchRowProps,
                    children: [searchInfo.node]
                ))
            }
        }

        // Build the full nav bar header (or empty if hidden)
        let navBarProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-navigation-bar"),
            "border-bottom": .style(name: "border-bottom",
                                     value: hasVisibleChrome ? NavigationChromeStyle.separator : "none"),
            // Ensure the nav bar stays visible when it's inside a scroll container
            // (e.g. a NavigationStack embedded inside a TabView tab panel).
            "position": .style(name: "position", value: "sticky"),
            "top": .style(name: "top", value: "0"),
            "z-index": .style(name: "z-index", value: "10"),
        ]
        return VNode.element("header", props: navBarProps, children: navBarSections)

    }
}
