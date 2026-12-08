/// Browser-side uniform type identifiers supported by Raven.
public struct UTType: Hashable, Sendable {
    public let identifier: String
    public let preferredMIMEType: String?
    public static let json = UTType(identifier: "public.json", preferredMIMEType: "application/json")
    public static let plainText = UTType(identifier: "public.plain-text", preferredMIMEType: "text/plain")
    public static let text = UTType(identifier: "public.text", preferredMIMEType: "text/plain")
    public static let item = UTType(identifier: "public.item", preferredMIMEType: nil)
    public static let data = UTType(identifier: "public.data", preferredMIMEType: "application/octet-stream")
}
