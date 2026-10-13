/// The answer of an asynchronous check.
public enum AsyncCheckResult: Sendable, Equatable {
    /// The value passed, with an optional message to show under the field, such as
    /// "@halil is available".
    case valid(String?)
    /// The value failed, with the error to show.
    case invalid(String)
}

/// A check that needs to wait for something, such as asking a server whether a username is
/// still available.
///
/// A field runs its asynchronous rule only once every synchronous rule passes, and waits for
/// `debounce` after the last edit first, so typing `h`, `ha`, `hal` makes one request:
///
/// ```swift
/// let username = FormField("username", initialValue: "", rules: [.required(), .minLength(3)],
///     asyncRule: AsyncValidationRule(debounce: .milliseconds(500)) { name in
///         try await api.isAvailable(name) ? .valid("@\(name) is available") : .invalid("That name is taken.")
///     })
/// ```
///
/// A check that throws leaves the field in ``AsyncValidationState/failed(_:)`` with the error's
/// description (or ``failureMessage``), and the form does not submit.
public struct AsyncValidationRule<Value: Sendable>: Sendable {
    /// How long to wait after the last edit before checking.
    public var debounce: Duration
    /// The text shown under the field while the check runs.
    public var checkingMessage: String?
    /// The error shown when the check throws; `nil` shows the error's own description.
    public var failureMessage: String?

    private let check: @Sendable (Value) async throws -> AsyncCheckResult

    public init(
        debounce: Duration = .milliseconds(400),
        checkingMessage: String? = "Checking…",
        failureMessage: String? = nil,
        _ check: @escaping @Sendable (Value) async throws -> AsyncCheckResult
    ) {
        self.debounce = debounce
        self.checkingMessage = checkingMessage
        self.failureMessage = failureMessage
        self.check = check
    }

    /// Runs the check for `value`.
    public func validate(_ value: Value) async throws -> AsyncCheckResult {
        try await check(value)
    }
}

/// Where a field's asynchronous check stands.
public enum AsyncValidationState: Sendable, Equatable {
    /// No check has run for the current value (or the field has no asynchronous rule, or a
    /// synchronous rule fails).
    case idle
    /// The value changed; the check starts once the debounce interval has passed.
    case pending
    /// The check is running.
    case checking
    /// The check passed, with an optional message.
    case valid(String?)
    /// The check failed with this error.
    case invalid(String)
    /// The check itself could not run (offline, server error), with this message.
    case failed(String)

    /// Whether a check is waiting or running.
    public var isChecking: Bool {
        switch self {
        case .pending, .checking: true
        default: false
        }
    }

    /// The error to show, for ``invalid(_:)`` and ``failed(_:)``.
    public var errorMessage: String? {
        switch self {
        case let .invalid(message), let .failed(message): message
        default: nil
        }
    }

    /// The message of a passed check.
    public var successMessage: String? {
        if case let .valid(message) = self { return message }
        return nil
    }

    /// Whether the check passed.
    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}
