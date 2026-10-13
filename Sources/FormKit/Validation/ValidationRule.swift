import Foundation

/// A synchronous check of a field value that answers an error message, or `nil` when the value
/// passes.
///
/// Rules compose as an array; the first rule that fails gives the field its error:
///
/// ```swift
/// let email = FormField("email", initialValue: "", rules: [.required(), .email()])
/// let confirm = FormField("confirm", initialValue: "", rules: [
///     .required("Repeat your password."),
///     .matches("password", message: "Passwords don't match."),
/// ])
/// ```
///
/// Format rules for strings (``email(_:)``, ``minLength(_:message:)``, ``regex(_:message:)`` and
/// the like) accept an empty string, so optional fields can still have a format. Add
/// ``required(_:)`` to make a field mandatory.
public struct ValidationRule<Value: Sendable>: Sendable {
    private let check: @Sendable (Value, ValidationContext) -> String?

    /// A rule that can look at the other fields of the form through the context.
    public init(_ check: @escaping @Sendable (Value, ValidationContext) -> String?) {
        self.check = check
    }

    /// A rule that fails with `message` whenever `isValid` returns `false`.
    public init(message: String, _ isValid: @escaping @Sendable (Value) -> Bool) {
        self.check = { value, _ in isValid(value) ? nil : message }
    }

    /// Checks `value`, answering the error message or `nil` when it passes.
    public func validate(_ value: Value, in context: ValidationContext = .empty) -> String? {
        check(value, context)
    }

    /// A rule that fails with `message` whenever `isValid` returns `false`.
    public static func custom(_ message: String, _ isValid: @escaping @Sendable (Value) -> Bool) -> ValidationRule {
        ValidationRule(message: message, isValid)
    }

    /// This rule, checked only while `condition` is true for the value and the other fields.
    public func when(_ condition: @escaping @Sendable (Value, ValidationContext) -> Bool) -> ValidationRule {
        let check = self.check
        return ValidationRule { value, context in
            condition(value, context) ? check(value, context) : nil
        }
    }

    /// This rule with another error message.
    public func message(_ message: String) -> ValidationRule {
        let check = self.check
        return ValidationRule { value, context in
            check(value, context) == nil ? nil : message
        }
    }
}

extension Array {
    /// The error of the first rule in the array that fails, or `nil` when every rule passes.
    public func firstError<Value: Sendable>(for value: Value, in context: ValidationContext = .empty) -> String?
    where Element == ValidationRule<Value> {
        for rule in self {
            if let message = rule.validate(value, in: context) {
                return message
            }
        }
        return nil
    }
}

// MARK: - Equatable and Comparable values

extension ValidationRule where Value: Equatable {
    /// Fails unless the value equals the value of the field `other`, such as a password
    /// confirmation.
    public static func matches(_ other: FieldID, message: String = "The values don't match.") -> ValidationRule {
        ValidationRule { value, context in
            context.value(of: other, as: Value.self) == value ? nil : message
        }
    }

    /// Fails when the value is one of `values`.
    public static func notOneOf(_ values: [Value], message: String) -> ValidationRule {
        ValidationRule(message: message) { !values.contains($0) }
    }
}

extension ValidationRule where Value: Comparable {
    /// Fails unless the value lies in `range`.
    public static func range(_ range: ClosedRange<Value>, message: String) -> ValidationRule {
        ValidationRule(message: message) { range.contains($0) }
    }

    /// Fails when the value is less than `minimum`.
    public static func atLeast(_ minimum: Value, message: String) -> ValidationRule {
        ValidationRule(message: message) { $0 >= minimum }
    }

    /// Fails when the value is greater than `maximum`.
    public static func atMost(_ maximum: Value, message: String) -> ValidationRule {
        ValidationRule(message: message) { $0 <= maximum }
    }
}

// MARK: - Booleans

extension ValidationRule where Value == Bool {
    /// Fails unless the value is `true`, for a terms of service toggle and the like.
    public static func accepted(_ message: String = "This must be accepted.") -> ValidationRule {
        ValidationRule(message: message) { $0 }
    }
}

// MARK: - Optional values

extension ValidationRule {
    /// Fails when the value is `nil`, for pickers without a default choice.
    public static func selected<Wrapped: Sendable>(_ message: String = "Make a selection.") -> ValidationRule
    where Value == Wrapped? {
        ValidationRule(message: message) { $0 != nil }
    }
}
