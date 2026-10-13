/// When a field starts showing its error.
///
/// Whatever the policy, every error shows once the person tries to submit the form, and a field
/// can be told to show its error right away with ``FormField/revealError()``.
public enum ErrorDisplayPolicy: Sendable, Hashable, CaseIterable {
    /// As soon as the person edits the field: instant feedback while typing.
    case onChange
    /// Once the person leaves the field after focusing it: no red text while still typing.
    case onBlur
    /// Only after the person tries to submit the form.
    case onSubmit
}

/// Where the submission of a form stands.
public enum SubmitState: Sendable, Equatable {
    /// Nothing is happening; the form can be submitted.
    case idle
    /// The fields are being validated, including any asynchronous checks.
    case validating
    /// Validation failed; `errorCount` fields need attention.
    case invalid(errorCount: Int)
    /// The submit action is running.
    case submitting
    /// The submit action finished, with an optional message.
    case success(message: String?)
    /// The submit action threw, with the error's message.
    case failure(message: String)

    /// Whether the form is validating or submitting; a second submit is ignored meanwhile.
    public var isBusy: Bool {
        switch self {
        case .validating, .submitting: true
        default: false
        }
    }

    /// Whether the last submission succeeded.
    public var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    /// The message for ``success(message:)`` or ``failure(message:)``, or a sentence for
    /// ``invalid(errorCount:)``.
    public var message: String? {
        switch self {
        case .idle, .validating, .submitting:
            nil
        case let .invalid(count):
            count == 1 ? "Fix 1 field to continue." : "Fix \(count) fields to continue."
        case let .success(message):
            message
        case let .failure(message):
            message
        }
    }
}
