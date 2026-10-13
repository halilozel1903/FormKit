import Foundation
import Observation

/// What a ``FormState`` needs from each of its fields, whatever their value type.
@MainActor
public protocol FormFieldProtocol: AnyObject {
    /// The field's id, used for focus and by rules that look at other fields.
    var id: FieldID { get }
    /// The current value, for the ``ValidationContext``.
    var anyValue: any Sendable { get }
    /// Whether the field takes part in focus chaining (text fields do, toggles usually don't).
    var isFocusable: Bool { get }
    /// The current error, shown or not.
    var error: String? { get }
    /// The error the field shows right now, following its ``ErrorDisplayPolicy``.
    var visibleError: String? { get }
    /// Whether every rule passes, including the asynchronous one.
    var isValid: Bool { get }
    /// Whether an asynchronous check is waiting or running.
    var isChecking: Bool { get }
    /// Runs every rule now, the asynchronous one included and without its debounce.
    @discardableResult func validate() async -> Bool
    /// Puts the field back to its initial value and state.
    func reset()
}

/// One field of a form: its value, its rules, and what the person has done with it so far.
///
/// ```swift
/// @MainActor
/// final class SignUpModel {
///     let form: FormState
///     let email: FormField<String>
///     let password: FormField<String>
///     let confirm: FormField<String>
///
///     init() {
///         let form = FormState(errorPolicy: .onBlur)
///         self.form = form
///         email = form.field("email", initialValue: "", rules: [.required(), .email()])
///         password = form.field("password", initialValue: "", rules: [.required(), .minLength(8)])
///         confirm = form.field("confirm", initialValue: "", rules: [.matches("password", message: "Passwords don't match.")])
///     }
/// }
/// ```
///
/// Bind the value with `$field.value` (through `@Bindable`), or use ``ValidatedTextField``,
/// which also handles focus, the error message and the status icon.
@Observable
@MainActor
public final class FormField<Value: Equatable & Sendable>: FormFieldProtocol {
    /// The field's id.
    public let id: FieldID
    /// The value the field starts with, and returns to on ``reset()``.
    public let initialValue: Value
    /// The synchronous rules, checked in order; the first failure is the field's error.
    public var rules: [ValidationRule<Value>]
    /// An optional asynchronous rule, checked once every synchronous rule passes.
    public var asyncRule: AsyncValidationRule<Value>?
    /// This field's error display policy; `nil` uses the form's.
    public var policy: ErrorDisplayPolicy?
    /// Whether the field takes part in focus chaining.
    public let isFocusable: Bool
    /// Applied to every new value before it is stored, such as ``InputFormat/cardNumber(_:)``.
    @ObservationIgnored public var format: ((Value) -> Value)?

    /// Whether the person (or your code) changed the value since the field was created or reset.
    public private(set) var isDirty = false
    /// Whether the field has focus, as reported by ``focusChanged(_:)``.
    public private(set) var isFocused = false
    /// Whether the field lost focus at least once (or ``markTouched()`` was called).
    public private(set) var isTouched = false
    /// Whether ``revealError()`` asked to show the error whatever the policy.
    public private(set) var isErrorRevealed = false
    /// Where the asynchronous check stands.
    public private(set) var asyncState: AsyncValidationState = .idle

    /// The form the field belongs to, if any.
    @ObservationIgnored public internal(set) weak var form: FormState?

    private var storage: Value
    @ObservationIgnored private var checkTask: Task<Void, Never>?
    @ObservationIgnored private var checkedValue: Value?
    /// Bumped whenever a check is scheduled, started or cancelled; only the latest check may
    /// write ``asyncState``.
    @ObservationIgnored private var checkGeneration = 0

    /// Creates a field, and registers it with `form` when one is given.
    public init(
        _ id: FieldID,
        initialValue: Value,
        rules: [ValidationRule<Value>] = [],
        asyncRule: AsyncValidationRule<Value>? = nil,
        policy: ErrorDisplayPolicy? = nil,
        focusable: Bool = true,
        format: ((Value) -> Value)? = nil,
        in form: FormState? = nil
    ) {
        self.id = id
        self.initialValue = initialValue
        self.rules = rules
        self.asyncRule = asyncRule
        self.policy = policy
        self.isFocusable = focusable
        self.format = format
        self.storage = format?(initialValue) ?? initialValue
        form?.register(self)
    }

    // MARK: Value

    /// The current value. Setting it formats it, marks the field dirty, resets a finished
    /// submission of the form to idle, and schedules the asynchronous check.
    public var value: Value {
        get { storage }
        set {
            let formatted = format?(newValue) ?? newValue
            guard formatted != storage else { return }
            storage = formatted
            valueDidChange()
        }
    }

    public var anyValue: any Sendable { storage }

    /// Whether the value differs from ``initialValue``.
    public var isModified: Bool { storage != initialValue }

    // MARK: Validation

    /// The error of the first synchronous rule that fails, or `nil`.
    public var syncError: String? {
        rules.firstError(for: storage, in: form?.context ?? .empty)
    }

    /// The field's error, from a synchronous rule or the asynchronous check, whether shown or not.
    public var error: String? {
        syncError ?? asyncState.errorMessage
    }

    /// Whether every rule passes. With an asynchronous rule, its check must have passed for the
    /// current value too.
    public var isValid: Bool {
        guard syncError == nil else { return false }
        return asyncRule == nil || asyncState.isValid
    }

    /// Whether the asynchronous check is waiting for its debounce or running.
    public var isChecking: Bool { asyncState.isChecking }

    /// The policy in effect: the field's own, else the form's, else ``ErrorDisplayPolicy/onChange``.
    public var effectivePolicy: ErrorDisplayPolicy {
        policy ?? form?.errorPolicy ?? .onChange
    }

    /// Whether the field shows its validation result now: after a submit attempt, after
    /// ``revealError()``, or as its policy says.
    public var showsValidation: Bool {
        if isErrorRevealed || form?.hasAttemptedSubmit == true { return true }
        switch effectivePolicy {
        case .onChange: return isDirty
        case .onBlur: return isTouched
        case .onSubmit: return false
        }
    }

    /// The error to show under the field right now, or `nil`.
    ///
    /// The answer of an asynchronous check ("That name is taken") shows as soon as it arrives for
    /// the ``ErrorDisplayPolicy/onChange`` and ``ErrorDisplayPolicy/onBlur`` policies, since the
    /// person is waiting for it.
    public var visibleError: String? {
        if showsValidation { return error }
        if effectivePolicy != .onSubmit, isDirty, syncError == nil {
            return asyncState.errorMessage
        }
        return nil
    }

    /// Whether the field should show that it is valid (a checkmark): it shows its validation
    /// result, or has an asynchronous answer, and every rule passes.
    public var isVisiblyValid: Bool {
        guard isValid, !isChecking else { return false }
        return showsValidation || (asyncRule != nil && isDirty && effectivePolicy != .onSubmit)
    }

    /// The message of a passed asynchronous check, such as "@halil is available".
    public var successMessage: String? {
        isVisiblyValid ? asyncState.successMessage : nil
    }

    /// Runs every rule now: the synchronous ones, then the asynchronous one without waiting for
    /// its debounce (an answer for the current value is reused). Returns ``isValid``.
    @discardableResult
    public func validate() async -> Bool {
        cancelPendingCheck()
        guard syncError == nil else {
            if asyncRule != nil { asyncState = .idle }
            return false
        }
        guard let asyncRule else { return true }
        if checkedValue == storage {
            if asyncState.isValid { return true }
            if case .invalid = asyncState { return false }
        }
        await runCheck(for: storage, rule: asyncRule)
        return isValid
    }

    /// Waits until a scheduled asynchronous check has finished (or was cancelled).
    public func waitForPendingCheck() async {
        await checkTask?.value
    }

    // MARK: Interaction

    /// Tells the field it gained or lost focus. Losing focus marks it touched, which shows its
    /// error under the ``ErrorDisplayPolicy/onBlur`` policy. ``ValidatedTextField`` calls this
    /// for you.
    public func focusChanged(_ focused: Bool) {
        if focused {
            isFocused = true
        } else if isFocused {
            isFocused = false
            isTouched = true
        }
    }

    /// Marks the field as visited, as if it had lost focus.
    public func markTouched() {
        isTouched = true
    }

    /// Shows the field's error from now on, whatever the policy.
    public func revealError() {
        isErrorRevealed = true
    }

    /// Puts the field back to its initial value, clean and untouched.
    public func reset() {
        cancelPendingCheck()
        storage = format?(initialValue) ?? initialValue
        isDirty = false
        isFocused = false
        isTouched = false
        isErrorRevealed = false
        asyncState = .idle
        checkedValue = nil
    }

    // MARK: Private

    private func valueDidChange() {
        isDirty = true
        form?.fieldDidChange()
        scheduleCheck()
    }

    private func cancelPendingCheck() {
        checkTask?.cancel()
        checkTask = nil
        checkGeneration += 1
    }

    private func scheduleCheck() {
        cancelPendingCheck()
        guard let asyncRule else { return }
        checkedValue = nil
        guard syncError == nil else {
            asyncState = .idle
            return
        }
        asyncState = .pending
        let value = storage
        let debounce = asyncRule.debounce
        checkTask = Task { [weak self] in
            if debounce > .zero {
                do {
                    try await Task.sleep(for: debounce)
                } catch {
                    return
                }
            }
            guard !Task.isCancelled else { return }
            await self?.runCheck(for: value, rule: asyncRule)
        }
    }

    private func runCheck(for value: Value, rule: AsyncValidationRule<Value>) async {
        checkGeneration += 1
        let generation = checkGeneration
        asyncState = .checking
        let result: AsyncValidationState
        do {
            switch try await rule.validate(value) {
            case let .valid(message): result = .valid(message)
            case let .invalid(message): result = .invalid(message)
            }
        } catch is CancellationError {
            if generation == checkGeneration { asyncState = .idle }
            return
        } catch {
            result = .failed(rule.failureMessage ?? FormState.message(for: error))
        }
        // The value changed, or another check started, while this one ran: that one owns the state.
        guard generation == checkGeneration, value == storage else { return }
        asyncState = result
        checkedValue = value
    }
}
