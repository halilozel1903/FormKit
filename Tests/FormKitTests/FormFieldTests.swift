import Testing
@testable import FormKit

@MainActor
@Suite("Form field state and error display policies")
struct FormFieldTests {
    @Test("a new field is clean, untouched and shows nothing")
    func initialState() {
        let field = FormField<String>("email", initialValue: "", rules: [.required(), .email()])
        #expect(field.value == "")
        #expect(!field.isDirty)
        #expect(!field.isTouched)
        #expect(field.error == "This field is required.")
        #expect(field.visibleError == nil)
        #expect(!field.isValid)
        #expect(!field.isVisiblyValid)
        #expect(field.asyncState == .idle)
    }

    @Test("onChange shows the error as soon as the value is edited")
    func onChangePolicy() {
        let field = FormField<String>("email", initialValue: "", rules: [.email()], policy: .onChange)
        field.value = "halil@"
        #expect(field.isDirty)
        #expect(field.visibleError == "Enter a valid email address.")
        field.value = "halil@example.com"
        #expect(field.visibleError == nil)
        #expect(field.isVisiblyValid)
    }

    @Test("onBlur waits until the field loses focus")
    func onBlurPolicy() {
        let field = FormField<String>("email", initialValue: "", rules: [.email()], policy: .onBlur)
        field.focusChanged(true)
        field.value = "halil@"
        #expect(field.isFocused)
        #expect(field.visibleError == nil)
        field.focusChanged(false)
        #expect(field.isTouched)
        #expect(!field.isFocused)
        #expect(field.visibleError == "Enter a valid email address.")
    }

    @Test("losing focus without having had it does not touch the field")
    func blurWithoutFocus() {
        let field = FormField<String>("name", initialValue: "", rules: [.required()], policy: .onBlur)
        field.focusChanged(false)
        #expect(!field.isTouched)
        field.markTouched()
        #expect(field.isTouched)
        #expect(field.visibleError == "This field is required.")
    }

    @Test("onSubmit hides errors until the form is submitted")
    func onSubmitPolicy() async {
        let form = FormState(errorPolicy: .onSubmit)
        let field = form.field("email", initialValue: "", rules: [.email()])
        field.value = "halil@"
        field.focusChanged(true)
        field.focusChanged(false)
        #expect(field.visibleError == nil)
        let submitted = await form.submit {}
        #expect(!submitted)
        #expect(field.visibleError == "Enter a valid email address.")
    }

    @Test("a field's own policy wins over the form's")
    func policyOverride() {
        let form = FormState(errorPolicy: .onSubmit)
        let field = form.field("username", initialValue: "", rules: [.minLength(3)], policy: .onChange)
        #expect(field.effectivePolicy == .onChange)
        field.value = "ha"
        #expect(field.visibleError == "Use at least 3 characters.")

        let standalone = FormField<String>("other", initialValue: "")
        #expect(standalone.effectivePolicy == .onChange)
    }

    @Test("revealError shows the error whatever the policy")
    func revealError() {
        let field = FormField<String>("name", initialValue: "", rules: [.required()], policy: .onSubmit)
        #expect(field.visibleError == nil)
        field.revealError()
        #expect(field.visibleError == "This field is required.")
    }

    @Test("setting the same value does not mark the field dirty")
    func sameValue() {
        let field = FormField<String>("name", initialValue: "Halil")
        field.value = "Halil"
        #expect(!field.isDirty)
        #expect(!field.isModified)
        field.value = "Halil Özel"
        #expect(field.isDirty)
        #expect(field.isModified)
    }

    @Test("format is applied to the initial and every new value")
    func format() {
        let field = FormField<String>("card", initialValue: "4242424242424242", format: InputFormat.cardNumber)
        #expect(field.value == "4242 4242 4242 4242")
        // A change that formats to the current value is not an edit.
        field.value = "4242-4242-4242-4242"
        #expect(!field.isDirty)
        field.value = "5555555555554444"
        #expect(field.value == "5555 5555 5555 4444")
        #expect(field.isDirty)
    }

    @Test("reset returns to the initial value and a clean state")
    func reset() {
        let field = FormField<String>("name", initialValue: "", rules: [.required()], policy: .onChange)
        field.value = "x"
        field.focusChanged(true)
        field.focusChanged(false)
        field.revealError()
        field.reset()
        #expect(field.value == "")
        #expect(!field.isDirty)
        #expect(!field.isTouched)
        #expect(!field.isErrorRevealed)
        #expect(field.visibleError == nil)
    }

    @Test("non-string fields work the same way")
    func otherValueTypes() {
        let terms = FormField<Bool>("terms", initialValue: false, rules: [.accepted("Accept the terms.")], focusable: false)
        #expect(!terms.isFocusable)
        #expect(terms.error == "Accept the terms.")
        terms.value = true
        #expect(terms.isValid)

        let guests = FormField<Int>("guests", initialValue: 0, rules: [.range(1...8, message: "1 to 8 guests")], policy: .onChange)
        guests.value = 9
        #expect(guests.visibleError == "1 to 8 guests")
        guests.value = 2
        #expect(guests.isVisiblyValid)
    }
}
