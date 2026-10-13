import Foundation
import Testing
@testable import FormKit

struct CardDeclined: LocalizedError {
    var errorDescription: String? { "Your card was declined." }
}

/// A sign-up form like the example app's.
@MainActor
final class SignUpForm {
    let form: FormState
    let name: FormField<String>
    let email: FormField<String>
    let password: FormField<String>
    let confirm: FormField<String>
    let terms: FormField<Bool>

    init() {
        // Use a local constant: `self.form` can't be read before every property is set.
        let form = FormState(errorPolicy: .onBlur)
        self.form = form
        name = form.field("name", initialValue: "", rules: [.required("Enter your name.")])
        email = form.field("email", initialValue: "", rules: [.required("Enter your email."), .email()])
        password = form.field("password", initialValue: "", rules: [.required("Choose a password."), .minLength(8)])
        confirm = form.field("confirm", initialValue: "", rules: [
            .required("Repeat your password."),
            .matches("password", message: "Passwords don't match."),
        ])
        terms = form.field("terms", initialValue: false, rules: [.accepted("Accept the terms to continue.")], focusable: false)
    }

    func fillValid() {
        name.value = "Halil Özel"
        email.value = "halil@example.com"
        password.value = "Sunset-2026!"
        confirm.value = "Sunset-2026!"
        terms.value = true
    }
}

@MainActor
@Suite("Form state, focus chaining and submission")
struct FormStateTests {
    @Test("fields register in order and share the form's context")
    func registration() {
        let model = SignUpForm()
        #expect(model.form.fields.map { $0.id } == ["name", "email", "password", "confirm", "terms"])
        #expect(model.email.form === model.form)
        model.form.register(model.email)
        #expect(model.form.fields.count == 5)
        #expect(model.form.field(withID: "password") === model.password)
        #expect(model.form.field(withID: "missing") == nil)

        model.password.value = "secret123"
        #expect(model.form.context.value(of: "password", as: String.self) == "secret123")
        #expect(model.form.context.value(of: "terms", as: Bool.self) == false)
    }

    @Test("matches follows the other field as it changes")
    func matchesAcrossFields() {
        let model = SignUpForm()
        model.password.value = "Sunset-2026!"
        model.confirm.value = "Sunset-2026"
        #expect(model.confirm.error == "Passwords don't match.")
        model.confirm.value = "Sunset-2026!"
        #expect(model.confirm.error == nil)
        model.password.value = "Sunrise-2026!"
        #expect(model.confirm.error == "Passwords don't match.")
    }

    @Test("Next moves through focusable fields in order")
    func focusChaining() {
        let model = SignUpForm()
        let form = model.form
        #expect(form.focusableFields == ["name", "email", "password", "confirm"])
        #expect(form.nextField(after: "name") == "email")
        #expect(form.nextField(after: "confirm") == nil)
        #expect(form.previousField(before: "email") == "name")
        #expect(form.previousField(before: "name") == nil)
        #expect(form.nextField(after: "terms") == nil)

        form.focusOrder = ["email", "name"]
        #expect(form.nextField(after: "email") == "name")
        #expect(form.nextField(after: "name") == nil)
        #expect(form.nextField(after: "password") == nil)
    }

    @Test("an invalid form does not run the action and reveals every error")
    func invalidSubmit() async {
        let model = SignUpForm()
        model.name.value = "Halil"
        model.email.value = "halil@"
        var ran = false

        let succeeded = await model.form.submit { ran = true }

        #expect(!succeeded)
        #expect(!ran)
        #expect(model.form.hasAttemptedSubmit)
        #expect(model.form.submitState == .invalid(errorCount: 4))
        #expect(model.form.submitState.message == "Fix 4 fields to continue.")
        #expect(model.form.firstInvalidField == "email")
        #expect(model.form.invalidFields == ["email", "password", "confirm", "terms"])
        #expect(model.email.visibleError == "Enter a valid email address.")
        #expect(model.terms.visibleError == "Accept the terms to continue.")
        #expect(model.form.visibleErrors.map { $0.id } == ["email", "password", "confirm", "terms"])
        #expect(model.name.isVisiblyValid)
    }

    @Test("a single invalid field reads in the singular")
    func singularMessage() {
        let state = SubmitState.invalid(errorCount: 1)
        #expect(state.message == "Fix 1 field to continue.")
        #expect(!state.isBusy)
        #expect(SubmitState.validating.isBusy)
        #expect(SubmitState.submitting.isBusy)
        #expect(SubmitState.success(message: nil).isSuccess)
    }

    @Test("a valid form goes through submitting to success")
    func successfulSubmit() async {
        let model = SignUpForm()
        model.fillValid()
        #expect(model.form.isValid)
        var stateDuringAction: SubmitState?

        let succeeded = await model.form.submit(successMessage: "Welcome aboard, Halil!") {
            stateDuringAction = model.form.submitState
        }

        #expect(succeeded)
        #expect(stateDuringAction == .submitting)
        #expect(model.form.submitState == .success(message: "Welcome aboard, Halil!"))
        #expect(model.form.submitState.message == "Welcome aboard, Halil!")
        #expect(model.form.firstInvalidField == nil)
    }

    @Test("a throwing action ends in failure with the error's description")
    func failedSubmit() async {
        let model = SignUpForm()
        model.fillValid()

        let succeeded = await model.form.submit { throw CardDeclined() }

        #expect(!succeeded)
        #expect(model.form.submitState == .failure(message: "Your card was declined."))
        #expect(model.form.submitState.message == "Your card was declined.")
    }

    @Test("editing a field after a submission goes back to idle")
    func editResetsSubmitState() async {
        let model = SignUpForm()
        _ = await model.form.submit {}
        #expect(model.form.submitState == .invalid(errorCount: 5))
        model.name.value = "Halil"
        #expect(model.form.submitState == .idle)
        // Errors stay visible after the first attempt.
        #expect(model.email.visibleError == "Enter your email.")
    }

    @Test("a second submit while busy is ignored")
    func busyGuard() async {
        let model = SignUpForm()
        model.fillValid()
        var nested: Bool?
        var runs = 0

        await model.form.submit {
            runs += 1
            nested = await model.form.submit { runs += 1 }
        }

        #expect(nested == false)
        #expect(runs == 1)
        #expect(model.form.canSubmit)
    }

    @Test("submit waits for asynchronous checks")
    func asyncChecksDuringSubmit() async {
        let form = FormState()
        let username = form.field(
            "username",
            initialValue: "",
            rules: [.required()],
            asyncRule: AsyncValidationRule(debounce: .seconds(60)) { name in
                name == "taken" ? .invalid("That username is taken.") : .valid(nil)
            }
        )

        username.value = "taken"
        #expect(form.isChecking)
        let first = await form.submit {}
        #expect(!first)
        #expect(form.submitState == .invalid(errorCount: 1))
        #expect(username.visibleError == "That username is taken.")

        username.value = "halil"
        let second = await form.submit {}
        #expect(second)
        #expect(form.submitState == .success(message: nil))
        #expect(!form.isChecking)
    }

    @Test("the first invalid field follows the focus order")
    func firstInvalidInFocusOrder() async {
        let model = SignUpForm()
        model.form.focusOrder = ["confirm", "password", "email", "name"]
        let valid = await model.form.validate()
        #expect(!valid)
        #expect(model.form.firstInvalidField == "confirm")
        // validate() alone does not touch the submit state.
        #expect(model.form.submitState == .idle)
        #expect(!model.form.hasAttemptedSubmit)
    }

    @Test("revealErrors and reset")
    func revealAndReset() async {
        let model = SignUpForm()
        model.form.revealErrors()
        #expect(model.name.visibleError == "Enter your name.")

        model.fillValid()
        _ = await model.form.submit {}
        #expect(model.form.submitState.isSuccess)

        model.form.reset()
        #expect(model.form.submitState == .idle)
        #expect(!model.form.hasAttemptedSubmit)
        #expect(model.name.value == "")
        #expect(model.terms.value == false)
        #expect(model.name.visibleError == nil)
    }

    @Test("resetSubmitState dismisses a failure")
    func resetSubmitState() async {
        let model = SignUpForm()
        model.fillValid()
        _ = await model.form.submit { throw CardDeclined() }
        model.form.resetSubmitState()
        #expect(model.form.submitState == .idle)
    }
}
