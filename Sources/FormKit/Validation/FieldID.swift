/// Identifies a field inside a form.
///
/// Field ids are used for focus (`@FocusState private var focus: FieldID?`), for the focus order,
/// and by rules that look at another field, such as ``ValidationRule/matches(_:message:)``.
/// They can be written as string literals:
///
/// ```swift
/// let password = FormField<String>("password", initialValue: "")
/// ```
public struct FieldID: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }

    public var description: String { rawValue }
}

/// A snapshot of every field value of a form, handed to each rule.
///
/// Rules that compare a value with another field (for example "Confirm password" with "Password")
/// read the other value from the context.
public struct ValidationContext: Sendable {
    /// The values of the form's fields, by id.
    public var values: [FieldID: any Sendable]

    public init(values: [FieldID: any Sendable] = [:]) {
        self.values = values
    }

    /// The value of the field `id`, or `nil` when there is no such field or it holds another type.
    public func value<T>(of id: FieldID, as type: T.Type = T.self) -> T? {
        values[id] as? T
    }

    /// An empty context, for fields that are not part of a form.
    public static let empty = ValidationContext()
}
