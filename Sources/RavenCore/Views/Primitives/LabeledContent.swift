import Foundation

/// A labeled content view that displays a label alongside custom content in a two-column layout.
///
/// `LabeledContent` is a primitive view that renders a label-content pair in a horizontal layout,
/// commonly used in forms and preference panes for displaying key-value pairs or associated information.
///
/// ## Overview
///
/// Use `LabeledContent` to create form fields where a label describes the adjacent content.
/// The view automatically arranges the label and content in a two-column layout.
///
/// ## Basic Usage
///
/// Display a simple key-value pair with string values:
///
/// ```swift
/// LabeledContent("Name", value: user.name)
/// LabeledContent("Email", value: user.email)
/// LabeledContent("Age", value: "\(user.age)")
/// ```
///
/// ## Custom Content
///
/// Use a view builder for custom content beyond simple text:
///
/// ```swift
/// LabeledContent("Status") {
///     Text("Active")
///         .foregroundColor(.green)
/// }
///
/// LabeledContent("Rating") {
///     HStack(spacing: 2) {
///         ForEach(0..<5, id: \.self) { i in
///             Image(systemName: i < rating ? "star.fill" : "star")
///                 .foregroundColor(.yellow)
///         }
///     }
/// }
/// ```
///
/// ## In Forms
///
/// Use with Form containers for organized data entry:
///
/// ```swift
/// Form {
///     LabeledContent("Username", value: username)
///     LabeledContent("Email", value: email)
///     LabeledContent("Account Status") {
///         Text(accountActive ? "Active" : "Inactive")
///             .foregroundColor(accountActive ? .green : .red)
///     }
/// }
/// ```
///
/// ## Custom Labels
///
/// Use view builders for both label and content:
///
/// ```swift
/// LabeledContent(
///     content: {
///         Text(value)
///             .font(.body)
///     },
///     label: {
///         HStack {
///             Image(systemName: "person")
///             Text("Name")
///         }
///     }
/// )
/// ```
///
/// ## Best Practices
///
/// - Keep labels concise and descriptive
/// - Use consistent label width for aligned layouts
/// - Use with Form for better visual hierarchy
/// - Pair with appropriate content types for clarity
///
/// ## See Also
///
/// - ``Form``
/// - ``Text``
/// - ``Label``
public struct LabeledContent<Label: View, Content: View>: View, PrimitiveView, Sendable {
    public typealias Body = Never

    /// The label view
    private let label: Label

    /// The content view
    private let content: Content

    // MARK: - Initializers

    /// Creates a labeled content view with custom label and content views.
    ///
    /// - Parameters:
    ///   - content: A view builder that creates the content.
    ///   - label: A view builder that creates the label.
    @MainActor public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.content = content()
        self.label = label()
    }

    // MARK: - VNode Conversion

    /// Converts this LabeledContent to a virtual DOM node.
    ///
    /// The LabeledContent is rendered as a `<div>` with flexbox row layout containing:
    /// - A label `<div>` with flex-basis for consistent width
    /// - A content `<div>` that fills remaining space
    /// - CSS classes for styling
    /// - Proper spacing between label and content
    ///
    /// - Returns: A VNode configured as a horizontal labeled content container.
    @MainActor public func toVNode() -> VNode {
        // Create label container
        let labelProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content-label"),
            "color": .style(name: "color", value: "var(--system-label)"),
            "max-width": .style(name: "max-width", value: "48%")
        ]

        let labelNode = VNode.element(
            "div",
            props: labelProps,
            children: []
        )

        // Create content container
        let contentProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content-content"),
            "min-width": .style(name: "min-width", value: "0"),
            "overflow-wrap": .style(name: "overflow-wrap", value: "anywhere"),
            "text-align": .style(name: "text-align", value: "end"),
            "color": .style(name: "color", value: "var(--system-secondary-label)")
        ]

        let contentNode = VNode.element(
            "div",
            props: contentProps,
            children: []
        )

        // Create outer container with flexbox layout
        let containerProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content"),
            "display": .style(name: "display", value: "flex"),
            "justify-content": .style(name: "justify-content", value: "space-between"),
            "align-items": .style(name: "align-items", value: "baseline"),
            "gap": .style(name: "gap", value: "12px")
        ]

        return VNode.element(
            "div",
            props: containerProps,
            children: [labelNode, contentNode]
        )
    }
}

// MARK: - Convenience Initializers

extension LabeledContent where Label == Text, Content == Text {
    /// Creates a labeled content view with text label and string value.
    ///
    /// - Parameters:
    ///   - titleKey: A localized string key for the label.
    ///   - value: The string value to display as content.
    ///
    /// Example:
    /// ```swift
    /// LabeledContent("Name", value: user.name)
    /// LabeledContent("Email", value: user.email)
    /// ```
    @MainActor public init(
        _ titleKey: LocalizedStringKey,
        value: String
    ) {
        self.label = Text(titleKey)
        self.content = Text(value)
    }

    /// Creates a labeled content view with text label and string value.
    ///
    /// - Parameters:
    ///   - title: The string to display as the label.
    ///   - value: The string value to display as content.
    ///
    /// Example:
    /// ```swift
    /// LabeledContent("Username", value: username)
    /// LabeledContent("Status", value: "Active")
    /// ```
    @MainActor public init(
        _ title: String,
        value: String
    ) {
        self.label = Text(title)
        self.content = Text(value)
    }
}

extension LabeledContent where Label == Text {
    /// Creates a labeled content view with a text label and custom content.
    ///
    /// - Parameters:
    ///   - titleKey: A localized string key for the label.
    ///   - content: A view builder that creates the content.
    ///
    /// Example:
    /// ```swift
    /// LabeledContent("Status") {
    ///     Text("Active")
    ///         .foregroundColor(.green)
    /// }
    /// ```
    @MainActor public init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) {
        self.label = Text(titleKey)
        self.content = content()
    }

    /// Creates a labeled content view with a text label and custom content.
    ///
    /// - Parameters:
    ///   - title: The string to display as the label.
    ///   - content: A view builder that creates the content.
    ///
    /// Example:
    /// ```swift
    /// LabeledContent("Rating") {
    ///     HStack {
    ///         ForEach(0..<5, id: \.self) { _ in
    ///             Image(systemName: "star.fill")
    ///         }
    ///     }
    /// }
    /// ```
    @MainActor public init(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) {
        self.label = Text(title)
        self.content = content()
    }
}

// MARK: - Coordinator Renderable

extension LabeledContent: _CoordinatorRenderable {
    @MainActor public func _render(with context: any _RenderContext) -> VNode {
        // Render label
        let labelNode = context.renderChild(label)
        let labelProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content-label"),
            "color": .style(name: "color", value: "var(--system-label)"),
            "max-width": .style(name: "max-width", value: "48%")
        ]
        let labelChildren: [VNode]
        if case .fragment = labelNode.type {
            labelChildren = labelNode.children
        } else {
            labelChildren = [labelNode]
        }
        let labelContainer = VNode.element("div", props: labelProps, children: labelChildren)

        // Render content
        let contentNode = context.renderChild(content)
        let contentProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content-content"),
            "min-width": .style(name: "min-width", value: "0"),
            "overflow-wrap": .style(name: "overflow-wrap", value: "anywhere"),
            "text-align": .style(name: "text-align", value: "end"),
            "color": .style(name: "color", value: "var(--system-secondary-label)")
        ]
        let contentChildren: [VNode]
        if case .fragment = contentNode.type {
            contentChildren = contentNode.children
        } else {
            contentChildren = [contentNode]
        }
        let contentContainer = VNode.element("div", props: contentProps, children: contentChildren)

        // Outer container
        let containerProps: [String: VProperty] = [
            "class": .attribute(name: "class", value: "raven-labeled-content"),
            "display": .style(name: "display", value: "flex"),
            "justify-content": .style(name: "justify-content", value: "space-between"),
            "align-items": .style(name: "align-items", value: "baseline"),
            "gap": .style(name: "gap", value: "12px")
        ]
        return VNode.element("div", props: containerProps, children: [labelContainer, contentContainer])
    }
}
