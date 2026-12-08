import Foundation
import JavaScriptKit

/// Renders sheet presentations as HTML5 dialog elements.
///
/// The `SheetRenderer` creates sheet-style presentations that slide up from
/// the bottom of the screen. It supports:
///
/// - Drag indicator for visual feedback
/// - Swipe-to-dismiss gestures
/// - Multiple presentation detents (heights)
/// - Interactive dismiss control
/// - Smooth slide-up/down animations
///
/// ## Sheet Structure
///
/// ```html
/// <dialog class="raven-dialog raven-sheet">
///   <div class="raven-sheet-drag-indicator"></div>
///   <div class="raven-sheet-container">
///     <!-- Content -->
///   </div>
/// </dialog>
/// ```
///
/// ## Detent Support
///
/// Sheets can be sized using presentation detents:
/// - `.large` - Full height (default)
/// - `.medium` - Half height
/// - `.height(n)` - Fixed pixel height
/// - `.fraction(n)` - Percentage of available height
///
/// ## Interactive Dismissal
///
/// Sheets can be dismissed by:
/// - Swiping down (if not disabled)
/// - Tapping backdrop (if not disabled)
/// - Programmatic dismiss
@MainActor
public struct SheetRenderer: Sendable {
    // MARK: - Public Methods

    /// Renders a sheet presentation entry as a VNode.
    ///
    /// This method creates a complete sheet dialog with drag indicator,
    /// content container, and appropriate styling.
    ///
    /// - Parameters:
    ///   - entry: The presentation entry to render
    ///   - coordinator: The presentation coordinator
    /// - Returns: A VNode representing the sheet dialog
    public static func render(
        entry: PresentationEntry,
        coordinator: PresentationCoordinator,
        content: VNode
    ) -> VNode {
        // Check if interactive dismiss is disabled from environment
        let dismissDisabled = (entry.metadata["isInteractiveDismissDisabled"] as? Bool) ?? false

        // Create dismiss handler
        let dismissHandler = dismissDisabled ? nil : DialogRenderer.createBackdropClickHandler(
            presentationId: entry.id,
            coordinator: coordinator
        )

        // Build child elements
        var children: [VNode] = []

        // Add drag indicator
        children.append(createDragIndicator())

        // Add content container
        children.append(createContentContainer(content: content))

        // Create dialog with sheet styling
        var props: [String: VProperty] = [:]

        // Add detent styling if specified
        let detents = (entry.metadata["presentationDetents"] as? Set<PresentationDetent>) ?? [.large]
        let detent = detents.min { resolvedHeight(for: $0) < resolvedHeight(for: $1) } ?? .large
        props["style_--raven-sheet-height"] = .style(
            name: "--raven-sheet-height", value: cssHeight(for: detent)
        )
        props["data-raven-presentation-id"] = .attribute(
            name: "data-raven-presentation-id",
            value: entry.id.uuidString
        )

        return DialogRenderer.createDialog(
            type: "sheet",
            zIndex: entry.zIndex,
            dismissHandler: dismissHandler,
            children: children,
            additionalProps: props
        )
    }

    // MARK: - Private Methods

    /// Creates the drag indicator element.
    ///
    /// The drag indicator is a small horizontal bar at the top of the sheet
    /// that provides visual affordance for the swipe gesture.
    ///
    /// - Returns: A VNode for the drag indicator
    private static func createDragIndicator() -> VNode {
        return VNode.element(
            "div",
            props: [
                "class": .attribute(name: "class", value: "raven-sheet-drag-indicator"),
                "aria-hidden": .attribute(name: "aria-hidden", value: "true")
            ],
            children: []
        )
    }

    /// Creates the content container element.
    ///
    /// The content container wraps the sheet content and provides
    /// scrolling behavior if content exceeds the sheet height.
    ///
    /// - Parameter content: The content to display in the sheet
    /// - Returns: A VNode for the content container
    private static func createContentContainer(content: VNode) -> VNode {
        return VNode.element(
            "div",
            props: [
                "class": .attribute(name: "class", value: "raven-sheet-container"),
                "role": .attribute(name: "role", value: "document")
            ],
            children: [content]
        )
    }

    private static func resolvedHeight(for detent: PresentationDetent) -> Double {
        #if arch(wasm32)
        let height = JSObject.global.window.innerHeight.number ?? 800
        #else
        let height = 800.0
        #endif
        return detent.resolvedHeight(in: .init(maxDetentValue: height))
    }

    private static func cssHeight(for detent: PresentationDetent) -> String {
        switch detent.type {
        case .large: "94%"
        case .medium: "50%"
        case .fraction(let fraction): "\(min(1, max(0, fraction)) * 100)%"
        case .height(let height): "\(max(0, height))px"
        case .custom: "\(resolvedHeight(for: detent))px"
        }
    }

    /// Attaches swipe gesture handlers to a sheet element.
    ///
    /// This method should be called after the sheet is rendered to the DOM
    /// to enable swipe-to-dismiss functionality.
    ///
    /// - Parameters:
    ///   - nodeId: The NodeID of the dialog element
    ///   - presentationId: The ID of the presentation
    ///   - coordinator: The presentation coordinator
    ///   - dismissDisabled: Whether dismiss is disabled
    /// - Returns: A SwipeDismissHandler instance
    public static func attachSwipeHandler(
        nodeId: NodeID,
        presentationId: UUID,
        coordinator: PresentationCoordinator,
        dismissDisabled: Bool = false
    ) -> SwipeDismissHandler? {
        let bridge = DOMBridge.shared

        guard let dialogElement = bridge.getNode(id: nodeId) else {
            return nil
        }

        let handler = SwipeDismissHandler(
            dialogElement: dialogElement,
            dismissDisabled: dismissDisabled,
            onDismiss: { @MainActor in
                coordinator.dismiss(presentationId)
            }
        )

        handler.attach()
        return handler
    }

    /// Updates the detent for an active sheet.
    ///
    /// This method allows dynamically changing the sheet height by
    /// updating the detent value. The change is animated smoothly.
    ///
    /// - Parameters:
    ///   - nodeId: The NodeID of the dialog element
    ///   - detent: The new presentation detent
    public static func updateDetent(nodeId: NodeID, detent: PresentationDetent) {
        let bridge = DOMBridge.shared

        guard let dialogElement = bridge.getNode(id: nodeId) else {
            return
        }

        bridge.setStyle(
            element: dialogElement,
            name: "--raven-sheet-height",
            value: cssHeight(for: detent)
        )
    }

    /// Animates the sheet presentation.
    ///
    /// This method should be called after showing the dialog to trigger
    /// the slide-up animation.
    ///
    /// - Parameter nodeId: The NodeID of the dialog element
    public static func animatePresentation(nodeId: NodeID) async {
        // Animation is handled by CSS
        // This is a placeholder for any additional setup
        try? await Task.sleep(for: .milliseconds(50))
    }

    /// Animates the sheet dismissal.
    ///
    /// This method triggers the slide-down animation and waits for it
    /// to complete before removing the dialog.
    ///
    /// - Parameter nodeId: The NodeID of the dialog element
    public static func animateDismissal(nodeId: NodeID) async {
        await DialogRenderer.animateDismiss(
            dialogId: nodeId,
            duration: PresentationAnimations.fastDuration
        )
    }
}

// MARK: - Sheet Configuration

extension SheetRenderer {
    /// Configuration options for sheet presentations.
    ///
    /// These options can be stored in the presentation entry metadata
    /// to customize sheet behavior.
    public struct Configuration: Sendable, Codable {
        /// Available detents for the sheet
        public var detents: [String]

        /// The selected detent identifier
        public var selectedDetent: String?

        /// Whether interactive dismiss is disabled
        public var interactiveDismissDisabled: Bool

        /// Whether drag indicator should be shown
        public var showDragIndicator: Bool

        /// Creates a default configuration
        public init(
            detents: [String] = ["large"],
            selectedDetent: String? = nil,
            interactiveDismissDisabled: Bool = false,
            showDragIndicator: Bool = true
        ) {
            self.detents = detents
            self.selectedDetent = selectedDetent
            self.interactiveDismissDisabled = interactiveDismissDisabled
            self.showDragIndicator = showDragIndicator
        }

        /// Default configuration with large detent
        public static let `default` = Configuration()
    }
}
