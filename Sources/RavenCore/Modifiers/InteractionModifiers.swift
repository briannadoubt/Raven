import Foundation
import JavaScriptKit

// MARK: - Disabled Modifier

/// A view wrapper that disables user interaction with its content.
///
/// The disabled modifier prevents user interaction by setting CSS pointer-events to none,
/// reducing opacity, and changing the cursor style.
public struct _DisabledView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let disabled: Bool

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        guard disabled else {
            // If not disabled, return a transparent wrapper
            return VNode.element("div", props: [:], children: [])
        }

        let props: [String: VProperty] = [
            "pointer-events": .style(name: "pointer-events", value: "none"),
            "opacity": .style(name: "opacity", value: "0.5"),
            "cursor": .style(name: "cursor", value: "not-allowed")
        ]

        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - OnTapGesture Modifier

/// A view wrapper that handles tap/click events.
///
/// The onTapGesture modifier adds a click event handler to the view.
public struct _OnTapGestureView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let count: Int
    let action: @Sendable @MainActor () -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        // Non-coordinator path (AnyView.toVNode): use a random handler ID.
        // The runtime render coordinator provides stable handler IDs.
        let handlerID = UUID()
        let eventName = count == 2 ? "dblclick" : "click"
        let props: [String: VProperty] = [
            "on\(eventName.prefix(1).uppercased())\(eventName.dropFirst())": .eventHandler(event: eventName, handlerID: handlerID)
        ]

        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - OnAppear Modifier

/// A view wrapper that runs an action when the view appears.
///
/// The onAppear modifier uses IntersectionObserver or mount callbacks to detect
/// when the view becomes visible in the DOM.
public struct _OnAppearView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let action: @Sendable @MainActor () -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        // Non-coordinator path (AnyView.toVNode): use a random handler ID.
        // The runtime render coordinator provides stable handler IDs and
        // wires the lifecycle events to IntersectionObserver/mount tracking.
        let handlerID = UUID()
        let props: [String: VProperty] = [
            "data-on-appear": .eventHandler(event: "__ravenAppear", handlerID: handlerID)
        ]
        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - OnDisappear Modifier

/// A view wrapper that runs an action when the view disappears.
///
/// The onDisappear modifier uses IntersectionObserver or unmount callbacks to detect
/// when the view is removed from the DOM.
public struct _OnDisappearView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let action: @Sendable @MainActor () -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        // Non-coordinator path (AnyView.toVNode): use a random handler ID.
        // The runtime render coordinator provides stable handler IDs and
        // wires the lifecycle events to IntersectionObserver/mount tracking.
        let handlerID = UUID()
        let props: [String: VProperty] = [
            "data-on-disappear": .eventHandler(event: "__ravenDisappear", handlerID: handlerID)
        ]
        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - OnSubmit Modifier

/// A view wrapper that runs an action when a form or text field is submitted.
///
/// In a web context, this handles the "submit" event (pressing Return/Enter).
public struct _OnSubmitView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let action: @Sendable @MainActor () -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        let handlerID = UUID()
        let props: [String: VProperty] = [
            "data-on-submit": .eventHandler(event: "submit", handlerID: handlerID)
        ]
        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - SubmitLabel Modifier

/// Preferred return-key intent for submit-capable controls.
public enum SubmitLabel: String, Sendable, Hashable, CaseIterable {
    case `return`
    case done
    case go
    case send
    case join
    case route
    case search
    case `continue`
    case next
}

/// A view wrapper that records submit-label intent for descendant controls.
public struct _SubmitLabelView<Content: View>: View, PrimitiveView, Sendable {
    let content: Content
    let label: SubmitLabel

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        let props: [String: VProperty] = [
            "data-submit-label": .attribute(name: "data-submit-label", value: label.rawValue)
        ]
        return VNode.element("div", props: props, children: [])
    }
}

// MARK: - OnChange Modifier

/// A storage structure for onChange callbacks.
///
/// This stores the previous value and the action to perform when the value changes.
public struct OnChangeAction<V: Equatable & Sendable>: Sendable {
    let action: @Sendable @MainActor (V) -> Void
    var previousValue: V?

    init(action: @escaping @Sendable @MainActor (V) -> Void) {
        self.action = action
        self.previousValue = nil
    }
}

/// A view wrapper that monitors value changes and runs an action.
///
/// The onChange modifier watches a value and triggers an action when it changes.
public struct _OnChangeView<Content: View, V: Equatable & Sendable>: View, PrimitiveView, Sendable {
    let content: Content
    let value: V
    let action: @Sendable @MainActor (V) -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        // The onChange modifier doesn't add any visual elements
        // The actual change detection would be handled by the rendering system
        // which would compare the value between renders

        // For now, we create a transparent wrapper with a data attribute
        // that the renderer can use to track the value
        let handlerID = UUID()

        let props: [String: VProperty] = [
            "data-on-change": .eventHandler(event: "change", handlerID: handlerID),
            "data-change-id": .attribute(name: "data-change-id", value: handlerID.uuidString)
        ]

        return VNode.element("div", props: props, children: [])
    }
}

extension _OnChangeView: _CoordinatorRenderable {
    @MainActor private final class _Storage: NSObject {
        var previousValue: V?
    }

    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        // Run change detection during render (SwiftUI behavior: don't fire on first render).
        let storage = context.persistentState(create: { _Storage() })
        let prevValue = storage.previousValue
        if let prev = prevValue, prev != value {
            action(value)
        }
        storage.previousValue = value

        // `.onChange` doesn't introduce layout; it just forwards the content.
        return context.renderChild(content)
    }
}

/// A view wrapper that monitors value changes and runs an action with old/new values.
public struct _OnChangeOldNewView<Content: View, V: Equatable & Sendable>: View, PrimitiveView, Sendable {
    let content: Content
    let value: V
    let action: @Sendable @MainActor (_ oldValue: V, _ newValue: V) -> Void

    public typealias Body = Never

    @MainActor public func toVNode() -> VNode {
        // No-op wrapper for the non-coordinator path.
        VNode.element("div", props: [:], children: [])
    }
}

extension _OnChangeOldNewView: _CoordinatorRenderable {
    @MainActor private final class _Storage: NSObject {
        var previousValue: V?
    }

    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        // SwiftUI behavior: don't fire on first render.
        let storage = context.persistentState(create: { _Storage() })
        let prevValue = storage.previousValue
        if let prev = prevValue, prev != value {
            action(prev, value)
        }
        storage.previousValue = value
        return context.renderChild(content)
    }
}

// MARK: - View Extensions

extension View {
    /// Disables user interaction with this view.
    ///
    /// When disabled, the view cannot receive user input and appears dimmed.
    /// This is commonly used to prevent interaction with buttons or forms
    /// while waiting for an operation to complete.
    ///
    /// Example:
    /// ```swift
    /// Button("Submit") {
    ///     submitForm()
    /// }
    /// .disabled(isSubmitting)
    /// ```
    ///
    /// - Parameter disabled: A Boolean value that determines whether this view
    ///   should be disabled. When `true`, user interaction is disabled.
    /// - Returns: A view that prevents user interaction when disabled.
    @MainActor public func disabled(_ disabled: Bool) -> _DisabledView<Self> {
        _DisabledView(content: self, disabled: disabled)
    }

    /// Adds an action to perform when this view recognizes a tap gesture.
    ///
    /// Use this modifier to add tap gesture recognition to any view.
    /// The action is triggered after the specified number of taps.
    ///
    /// Example:
    /// ```swift
    /// Text("Tap me")
    ///     .onTapGesture {
    ///         print("Tapped!")
    ///     }
    ///
    /// Image("photo")
    ///     .onTapGesture(count: 2) {
    ///         print("Double tapped!")
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - count: The number of taps required to trigger the action. Defaults to 1.
    ///   - perform: The action to perform when the gesture is recognized.
    /// - Returns: A view that recognizes tap gestures.
    @MainActor public func onTapGesture(
        count: Int = 1,
        perform action: @escaping @Sendable @MainActor () -> Void
    ) -> _OnTapGestureView<Self> {
        _OnTapGestureView(content: self, count: count, action: action)
    }

    /// Adds an action to perform when this view appears.
    ///
    /// Use this modifier to perform setup or initialization when the view
    /// becomes visible in the DOM. This is commonly used for loading data
    /// or starting animations.
    ///
    /// Example:
    /// ```swift
    /// Text("Content")
    ///     .onAppear {
    ///         print("View appeared")
    ///         loadData()
    ///     }
    /// ```
    ///
    /// - Parameter perform: The action to perform when the view appears.
    /// - Returns: A view that runs the specified action when it appears.
    ///
    /// - Note: The action may be called multiple times if the view appears
    ///   and disappears multiple times during its lifetime.
    @MainActor public func onAppear(
        perform action: @escaping @Sendable @MainActor () -> Void
    ) -> _OnAppearView<Self> {
        _OnAppearView(content: self, action: action)
    }

    /// Adds an action to perform when this view disappears.
    ///
    /// Use this modifier to perform cleanup or teardown when the view
    /// is removed from the DOM. This is commonly used for releasing resources
    /// or stopping timers.
    ///
    /// Example:
    /// ```swift
    /// Text("Content")
    ///     .onDisappear {
    ///         print("View disappeared")
    ///         cleanup()
    ///     }
    /// ```
    ///
    /// - Parameter perform: The action to perform when the view disappears.
    /// - Returns: A view that runs the specified action when it disappears.
    ///
    /// - Note: The action may be called multiple times if the view appears
    ///   and disappears multiple times during its lifetime.
    @MainActor public func onDisappear(
        perform action: @escaping @Sendable @MainActor () -> Void
    ) -> _OnDisappearView<Self> {
        _OnDisappearView(content: self, action: action)
    }

    /// Adds an action to perform when the specified value changes.
    ///
    /// Use this modifier to respond to changes in a specific value.
    /// The action receives the new value as a parameter.
    ///
    /// Example:
    /// ```swift
    /// struct ContentView: View {
    ///     @State private var searchText = ""
    ///
    ///     var body: some View {
    ///         TextField("Search", text: $searchText)
    ///             .onChange(of: searchText) { newValue in
    ///                 performSearch(newValue)
    ///             }
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - value: The value to monitor for changes.
    ///   - perform: The action to perform when the value changes.
    ///     The action receives the new value as its parameter.
    /// - Returns: A view that runs the specified action when the value changes.
    ///
    /// - Note: The action is only called when the new value is different from
    ///   the previous value, as determined by the `Equatable` conformance.
    @MainActor public func onChange<V: Equatable & Sendable>(
        of value: V,
        perform action: @escaping @Sendable @MainActor (V) -> Void
    ) -> _OnChangeView<Self, V> {
        _OnChangeView(content: self, value: value, action: action)
    }

    /// Adds an action to perform when the specified value changes, providing old and new values.
    ///
    /// This overload matches SwiftUI's old/new callback shape used by many codebases.
    @MainActor public func onChange<V: Equatable & Sendable>(
        of value: V,
        perform action: @escaping @Sendable @MainActor (_ oldValue: V, _ newValue: V) -> Void
    ) -> _OnChangeOldNewView<Self, V> {
        _OnChangeOldNewView(content: self, value: value, action: action)
    }

    /// Adds an action to perform when the user submits a value (e.g., pressing
    /// Return in a text field).
    ///
    /// - Parameter action: The action to perform on submit.
    /// - Returns: A view that runs the specified action on submit.
    @MainActor public func onSubmit(
        _ action: @escaping @Sendable @MainActor () -> Void
    ) -> _OnSubmitView<Self> {
        _OnSubmitView(content: self, action: action)
    }

    /// Sets the preferred submit intent for controls inside this view hierarchy.
    @MainActor public func submitLabel(_ label: SubmitLabel) -> _SubmitLabelView<Self> {
        _SubmitLabelView(content: self, label: label)
    }
}

// MARK: - Modifier Renderable Conformances

extension _DisabledView: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        let node = context.renderChild(content)
        guard disabled else {
            return VNode.element("div", children: [node])
        }

        func disableControls(_ node: VNode) -> VNode {
            var props = node.props
            if case .element(let tag) = node.type,
               ["button", "input", "textarea", "select", "fieldset"].contains(tag) {
                props["disabled"] = .boolAttribute(name: "disabled", value: true)
            }
            return VNode(id: node.id, type: node.type, props: props,
                         children: node.children.map(disableControls), key: node.key, gestures: node.gestures)
        }

        return VNode.element("div", props: toVNode().props, children: [disableControls(node)])
    }
}

extension _OnTapGestureView: _ModifierRenderable {
    public var _modifiedContent: Content { content }
}

// MARK: - Coordinator-Based Rendering

extension _OnTapGestureView: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        let handlerID = context.registerClickHandler(action)
        let eventName = count == 2 ? "dblclick" : "click"

        let props: [String: VProperty] = [
            "on\(eventName.prefix(1).uppercased())\(eventName.dropFirst())": .eventHandler(event: eventName, handlerID: handlerID)
        ]

        let contentNode = context.renderChild(content)
        let children: [VNode]
        if case .fragment = contentNode.type {
            children = contentNode.children
        } else {
            children = [contentNode]
        }

        return VNode.element("div", props: props, children: children)
    }
}

extension _OnAppearView: _ModifierRenderable {
    public var _modifiedContent: Content { content }
}

extension _OnDisappearView: _ModifierRenderable {
    public var _modifiedContent: Content { content }
}

extension _OnAppearView: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        let handlerID = context.registerClickHandler(action)
        let props: [String: VProperty] = [
            "data-on-appear": .eventHandler(event: "__ravenAppear", handlerID: handlerID)
        ]

        let contentNode = context.renderChild(content)
        let children: [VNode]
        if case .fragment = contentNode.type {
            children = contentNode.children
        } else {
            children = [contentNode]
        }

        return VNode.element("div", props: props, children: children)
    }
}

extension _OnDisappearView: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        let handlerID = context.registerClickHandler(action)
        let props: [String: VProperty] = [
            "data-on-disappear": .eventHandler(event: "__ravenDisappear", handlerID: handlerID)
        ]

        let contentNode = context.renderChild(content)
        let children: [VNode]
        if case .fragment = contentNode.type {
            children = contentNode.children
        } else {
            children = [contentNode]
        }

        return VNode.element("div", props: props, children: children)
    }
}

extension _OnChangeView: _ModifierRenderable {
    public var _modifiedContent: Content { content }
}

extension _OnSubmitView: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        let node = context.renderChild(content)
        let handler = context.registerInputHandler { event in
            guard event.key.string == "Enter", event.isComposing.boolean != true,
                  event.target.tagName.string == "INPUT",
                  let type = event.target.type.string,
                  ["text", "search", "email", "tel", "url", "password", "number"].contains(type) else { return }
            _ = event.object?.preventDefault?()
            action()
        }
        return VNode.element("div", props: [
            "display": .style(name: "display", value: "contents"),
            "onKeyDown": .eventHandler(event: "keydown", handlerID: handler),
        ], children: [node])
    }
}

extension _SubmitLabelView: _ModifierRenderable {
    public var _modifiedContent: Content { content }
}
