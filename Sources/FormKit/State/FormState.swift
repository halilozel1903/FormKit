import Foundation
import Observation

/// A form: its fields in order, the error display policy, focus chaining and the submission.
///
/// ```swift
/// let form = FormState(errorPolicy: .onBlur)
/// let email = form.field("email", initialValue: "", rules: [.required(), .email()])
///
/// // Later, from a button:
/// let succeeded = await form.submit(successMessage: "Welcome!") {
///     try await api.signUp(email: email.value)
/// }
/// if !succeeded { focus = form.firstInvalidField }
/// ```
///
/// ``submit(successMessage:_:)`` validates every field (asynchronous checks included), runs
/// your action only when all of them pass, and moves ``submitState`` through
/// ``SubmitState/validating``, ``SubmitState/submitting`` and ``SubmitState/success(message:)``
/// or ``SubmitState/failure(message:)``.
@Observable
@MainActor
public final class FormState {
    /// When fields without a policy of their own show their errors.
    public var errorPolicy: ErrorDisplayPolicy
    /// Where the submission stands.
    public private(set) var submitState: SubmitState = .idle
    /// Whether the person tried to submit (or ``revealErrors()`` was called); every field shows
    /// its error from then on.
    public private(set) var hasAttemptedSubmit = false
    /// The first field, in form order, that failed the last validation.
    public private(set) var firstInvalidField: FieldID?
    /// The order the keyboard's Next button moves focus in. `nil` uses the order the fields were
    /// registered in, skipping fields that are not focusable.
    public var focusOrder: [FieldID]?

    /// The fields, in the order they were registered.
    @ObservationIgnored public private(set) var fields: [any FormFieldProtocol] = []

    public init(errorPolicy: ErrorDisplayPolicy = .onBlur) {
        self.errorPolicy = errorPolicy
    }

    // MARK: Fields

    /// Creates a field and registers it with this form.
    public func field<Value: Equatable & Sendable>(
        _ id: FieldID,
        initialValue: Value,
        rules: [ValidationRule<Value>] = [],
        asyncRule: AsyncValidationRule<Value>? = nil,
        policy: ErrorDisplayPolicy? = nil,
        focusable: Bool = true,
        format: ((Value) -> Value)? = nil
    ) -> FormField<Value> {
        FormField(
            id,
            initialValue: initialValue,
            rules: rules,
            asyncRule: asyncRule,
            policy: policy,
            focusable: focusable,
            format: format,
            in: self
        )
    }

    /// Adds a field to the form. Registering a field twice does nothing.
    public func register<Value: Equatable & Sendable>(_ field: FormField<Value>) {
        guard !fields.contains(where: { $0 === field }) else { return }
        fields.append(field)
        field.form = self
    }

    /// The field with this id, if any.
    public func field(withID id: FieldID) -> (any FormFieldProtocol)? {
        fields.first { $0.id == id }
    }

    /// Every field value by id, as handed to the rules.
    public var context: ValidationContext {
        var values: [FieldID: any Sendable] = [:]
        for field in fields where values[field.id] == nil {
            values[field.id] = field.anyValue
        }
        return ValidationContext(values: values)
    }

    // MARK: State

    /// Whether every field is valid, asynchronous checks included (a field whose check has not
    /// run yet is not valid).
    public var isValid: Bool {
        fields.allSatisfy { $0.isValid }
    }

    /// Whether any field is waiting for or running an asynchronous check.
    public var isChecking: Bool {
        fields.contains { $0.isChecking }
    }

    /// The ids of the fields that are not valid, in form order.
    public var invalidFields: [FieldID] {
        fields.filter { !$0.isValid }.map { $0.id }
    }

    /// The errors shown right now, in form order.
    public var visibleErrors: [(id: FieldID, message: String)] {
        fields.compactMap { field in
            field.visibleError.map { (id: field.id, message: $0) }
        }
    }

    /// Whether a submit would start now (nothing is validating or submitting).
    public var canSubmit: Bool {
        !submitState.isBusy
    }

    // MARK: Focus

    /// The focusable fields in focus order.
    public var focusableFields: [FieldID] {
        focusOrder ?? fields.filter { $0.isFocusable }.map { $0.id }
    }

    /// The field the keyboard's Next button moves to from `id`, or `nil` for the last one.
    public func nextField(after id: FieldID) -> FieldID? {
        let order = focusableFields
        guard let index = order.firstIndex(of: id), index + 1 < order.count else { return nil }
        return order[index + 1]
    }

    /// The field before `id` in focus order, or `nil` for the first one.
    public func previousField(before id: FieldID) -> FieldID? {
        let order = focusableFields
        guard let index = order.firstIndex(of: id), index > 0 else { return nil }
        return order[index - 1]
    }

    // MARK: Validation and submission

    /// Validates every field now, asynchronous checks included, and updates
    /// ``firstInvalidField``. Returns whether all of them are valid. Does not change
    /// ``submitState``.
    @discardableResult
    public func validate() async -> Bool {
        await validateFields() == 0
    }

    /// Validates the form and, when every field is valid, runs `action`.
    ///
    /// - Returns `false` without running anything while a submission is already in progress.
    /// - When a field is invalid, ``submitState`` becomes ``SubmitState/invalid(errorCount:)``,
    ///   every error shows, and ``firstInvalidField`` tells you where to move focus.
    /// - When `action` throws, ``submitState`` becomes ``SubmitState/failure(message:)`` with the
    ///   error's `LocalizedError.errorDescription` (or `localizedDescription`).
    /// - Otherwise it becomes ``SubmitState/success(message:)`` with `successMessage`.
    @discardableResult
    public func submit(
        successMessage: String? = nil,
        _ action: @MainActor () async throws -> Void
    ) async -> Bool {
        guard !submitState.isBusy else { return false }
        hasAttemptedSubmit = true
        submitState = .validating
        let errorCount = await validateFields()
        guard errorCount == 0 else {
            submitState = .invalid(errorCount: errorCount)
            return false
        }
        submitState = .submitting
        do {
            try await action()
            submitState = .success(message: successMessage)
            return true
        } catch {
            submitState = .failure(message: FormState.message(for: error))
            return false
        }
    }

    /// Shows every field's error, as if the person had tried to submit.
    public func revealErrors() {
        hasAttemptedSubmit = true
    }

    /// Puts the submission back to ``SubmitState/idle``, for example to dismiss a failure.
    public func resetSubmitState() {
        guard !submitState.isBusy else { return }
        submitState = .idle
    }

    /// Resets every field and the submission.
    public func reset() {
        for field in fields {
            field.reset()
        }
        hasAttemptedSubmit = false
        firstInvalidField = nil
        submitState = .idle
    }

    // MARK: Internal

    /// Called by a field whose value changed: a finished submission goes back to idle.
    func fieldDidChange() {
        switch submitState {
        case .invalid, .success, .failure:
            submitState = .idle
        case .idle, .validating, .submitting:
            break
        }
    }

    /// Validates every field in order and answers the number of invalid ones.
    private func validateFields() async -> Int {
        var errorCount = 0
        var firstInvalid: FieldID?
        for field in fields {
            let isValid = await field.validate()
            if !isValid {
                errorCount += 1
                if firstInvalid == nil { firstInvalid = field.id }
            }
        }
        // Prefer the first invalid field in focus order, so focus lands where the eye starts.
        let invalid = Set(fields.filter { !$0.isValid }.map { $0.id })
        firstInvalidField = focusableFields.first { invalid.contains($0) } ?? firstInvalid
        return errorCount
    }

    static func message(for error: any Error) -> String {
        if let localized = error as? any LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
