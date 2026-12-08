import Foundation
import UniformTypeIdentifiers

public protocol Transferable: Sendable {
    associatedtype Representation: TransferRepresentation
    @TransferRepresentationBuilder<Self> static var transferRepresentation: Representation { get }
}

@resultBuilder
public enum TransferRepresentationBuilder<Item: Transferable> {
    public static func buildExpression<R: TransferRepresentation>(_ value: R) -> R where R.Item == Item { value }
    public static func buildBlock<R: TransferRepresentation>(_ value: R) -> R where R.Item == Item { value }
}

public protocol TransferRepresentation: Sendable {
    associatedtype Item: Sendable
    var contentType: UTType { get }
    func export(_ item: Item) async throws -> Data
    func fileName(for item: Item) -> String?
}

public struct DataRepresentation<Item: Transferable>: TransferRepresentation {
    public let contentType: UTType
    private let exporting: @Sendable (Item) async throws -> Data
    private var name: (@Sendable (Item) -> String?)?

    public init(exportedContentType: UTType, exporting: @escaping @Sendable (Item) async throws -> Data) {
        contentType = exportedContentType
        self.exporting = exporting
    }

    public func suggestedFileName(_ name: @escaping @Sendable (Item) -> String?) -> Self {
        var copy = self
        copy.name = name
        return copy
    }

    public func export(_ item: Item) async throws -> Data { try await exporting(item) }
    public func fileName(for item: Item) -> String? { name?(item) }
}
