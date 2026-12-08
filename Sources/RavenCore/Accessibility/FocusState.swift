import Foundation

// MARK: - FocusState Property Wrapper

/// A property wrapper type that can read and write focus state for a view hierarchy.
///
/// Use `@FocusState` to track and control keyboard focus within your views. The framework
/// manages the storage for focus state properties and automatically updates views when
/// focus changes.
///
/// ## Overview
///
/// `@FocusState` is a property wrapper that manages keyboard focus within a view hierarchy.
/// It works with the `focused(_:equals:)` and `focusable(_:)` modifiers to create a
/// bidirectional connection between focus state and specific views.
///
/// ## Basic Usage
///
/// Use `@FocusState` with a boolean value to track simple focus states:
///
/// ```swift
/// struct LoginForm: View {
///     @FocusState private var isUsernameFocused: Bool
///     @State private var username = ""
///
///     var body: some View {
///         TextField("Username", text: $username)
///             .focused($isUsernameFocused)
///             .onAppear {
///                 isUsernameFocused = true  // Focus username field on appear
///             }
///     }
/// }
/// ```
///
/// ## Focus with Enum Values
///
/// Use `@FocusState` with an optional Hashable type to manage focus across multiple fields:
///
/// ```swift
/// struct SignupForm: View {
///     enum Field: Hashable {
///         case username
///         case email
///         case password
///     }
///
///     @FocusState private var focusedField: Field?
///     @State private var username = ""
///     @State private var email = ""
///     @State private var password = ""
///
///     var body: some View {
///         VStack {
///             TextField("Username", text: $username)
///                 .focused($focusedField, equals: .username)
///
///             TextField("Email", text: $email)
///                 .focused($focusedField, equals: .email)
///
///             SecureField("Password", text: $password)
///                 .focused($focusedField, equals: .password)
///
///             Button("Next") {
///                 // Cycle through fields
///                 switch focusedField {
///                 case .username: focusedField = .email
///                 case .email: focusedField = .password
///                 case .password: focusedField = nil
///                 case nil: focusedField = .username
///                 }
///             }
///         }
///     }
/// }
/// ```
///
/// ## Best Practices
///
/// - Always declare `@FocusState` properties as `private` to prevent external modification
/// - Use enums for managing focus across multiple related fields
/// - Consider accessibility when programmatically changing focus
/// - Test focus behavior with keyboard navigation
///
/// ## See Also
///
/// - ``FocusManager``
/// - ``View/focused(_:)``
/// - ``View/focused(_:equals:)``
@MainActor
@propertyWrapper
public struct FocusState<Value: Sendable>: DynamicProperty {
    private let state: State<Value>

    public init(wrappedValue: Value, file: String = #fileID, line: Int = #line, column: Int = #column) {
        state = State(wrappedValue: wrappedValue, file: file, line: line, column: column)
    }

    public var wrappedValue: Value {
        get { state.wrappedValue }
        nonmutating set { state.wrappedValue = newValue }
    }

    public var projectedValue: FocusBinding<Value> {
        FocusBinding(binding: state.projectedValue)
    }

    internal func setUpdateCallback(_ callback: @escaping @Sendable @MainActor () -> Void) {
        state.setUpdateCallback(callback)
    }

    public typealias Binding = FocusBinding<Value>
}

/// A two-way binding between a focus state and its controls.
@MainActor
public struct FocusBinding<Value: Sendable>: Sendable {
    fileprivate let binding: Binding<Value>

    public var wrappedValue: Value {
        get { binding.wrappedValue }
        nonmutating set { binding.wrappedValue = newValue }
    }
}

extension FocusState where Value == Bool {
    public init(file: String = #fileID, line: Int = #line, column: Int = #column) {
        self.init(wrappedValue: false, file: file, line: line, column: column)
    }
}

extension FocusState where Value: Hashable {
    public init<Wrapped>(file: String = #fileID, line: Int = #line, column: Int = #column)
    where Value == Wrapped?, Wrapped: Hashable {
        self.init(wrappedValue: nil, file: file, line: line, column: column)
    }
}
