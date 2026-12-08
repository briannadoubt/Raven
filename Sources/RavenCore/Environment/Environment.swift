import Foundation

@MainActor
package protocol _EnvironmentProperty {
    func _captureEnvironment()
}

/// A property wrapper that reads a value from the environment.
///
/// Use the `@Environment` property wrapper to read values that have been
/// set in the environment using the `.environment()` modifier. The wrapper
/// takes a key path to a property on `EnvironmentValues`.
///
/// Example:
/// ```swift
/// struct MyView: View {
///     @Environment(\.colorScheme) var colorScheme
///     @Environment(\.font) var font
///
///     var body: some View {
///         Text(colorScheme == .dark ? "Dark" : "Light")
///     }
/// }
/// ```
///
/// Environment values propagate down the view hierarchy, so child views
/// inherit values from their parent views unless overridden.
@propertyWrapper
public struct Environment<Value>: @unchecked Sendable, _EnvironmentProperty {
    private enum _Source {
        case keyPath(KeyPath<EnvironmentValues, Value>)
        case objectType(ObjectIdentifier)
    }

    /// The environment source (key path or type-based lookup).
    private let source: _Source

    @MainActor
    private final class Snapshot {
        var values: EnvironmentValues?
        var object: AnyObject?

        nonisolated init() {}
    }

    private let snapshot = Snapshot()

    /// The current value read from the environment.
    ///
    /// This property provides read-only access to the environment value.
    /// The value is resolved using the key path on the current environment values.
    @MainActor
    public var wrappedValue: Value {
        switch source {
        case .keyPath(let keyPath):
            guard let environmentValues = snapshot.values else {
                // No injected values: fall back to dynamically-scoped environment.
                return EnvironmentValues._current[keyPath: keyPath]
            }
            return environmentValues[keyPath: keyPath]
        case .objectType(let id):
            guard let obj = (snapshot.object ?? EnvironmentValues._currentObjects[id]) as? Value else {
                fatalError("Missing environment object for type \(Value.self). Set it with .environment(\(Value.self).self, ...).")
            }
            return obj
        }
    }

    /// Creates an environment property that reads the value at the specified key path.
    ///
    /// - Parameter keyPath: A key path to a property on `EnvironmentValues`.
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {
        self.source = .keyPath(keyPath)
    }

    /// Creates an environment property that reads a reference-typed value by its type.
    ///
    /// This matches SwiftUI's `@Environment(T.self)` API surface.
    public init(_ type: Value.Type) where Value: AnyObject {
        self.source = .objectType(ObjectIdentifier(type))
    }

    @MainActor
    package func _captureEnvironment() {
        switch source {
        case .keyPath:
            snapshot.values = EnvironmentValues._current
        case .objectType(let id):
            snapshot.object = EnvironmentValues._currentObjects[id]
        }
    }
}

// MARK: - EnvironmentReader View

/// A view that reads environment values and passes them to a content closure.
///
/// This is an internal utility for accessing environment values in the rendering system.
/// It's similar to SwiftUI's approach but adapted for Raven's architecture.
internal struct EnvironmentReader<Content: View>: View {
    /// The closure that builds content based on environment values
    private let content: @Sendable (EnvironmentValues) -> Content

    init(@ViewBuilder content: @escaping @Sendable (EnvironmentValues) -> Content) {
        self.content = content
    }

    var body: Never {
        fatalError("EnvironmentReader.body should never be called")
    }

    /// Builds the content view using the provided environment values.
    @MainActor
    func build(with environmentValues: EnvironmentValues) -> Content {
        content(environmentValues)
    }
}
