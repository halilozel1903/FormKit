import FormKit
import SwiftUI

/// The sign-up form's fields and rules.
@MainActor
final class SignUpModel {
    let form: FormState
    let username: FormField<String>
    let email: FormField<String>
    let password: FormField<String>
    let confirm: FormField<String>
    let terms: FormField<Bool>
    private let service: AccountService

    init(service: AccountService = AccountService()) {
        let form = FormState(errorPolicy: .onBlur)
        self.form = form
        self.service = service

        username = form.field(
            "username",
            initialValue: "",
            rules: [
                .required("Choose a username."),
                .minLength(3),
                .maxLength(20),
                .regex(#"[a-z0-9._]+"#, message: "Use lowercase letters, numbers, dots and underscores."),
            ],
            asyncRule: AsyncValidationRule(debounce: .milliseconds(500), checkingMessage: "Checking availability…") { name in
                try await service.isAvailable(name)
                    ? .valid("@\(name) is available")
                    : .invalid("@\(name) is already taken.")
            },
            // Availability is worth showing while typing.
            policy: .onChange,
            format: InputFormat.username
        )
        email = form.field("email", initialValue: "", rules: [.required("Enter your email address."), .email()])
        password = form.field(
            "password",
            initialValue: "",
            rules: [
                .required("Choose a password."),
                .minLength(8),
                .passwordStrength(atLeast: .fair, message: "Add numbers, symbols or uppercase letters."),
            ]
        )
        confirm = form.field(
            "confirm",
            initialValue: "",
            rules: [.required("Repeat your password."), .matches("password", message: "Passwords don't match.")]
        )
        terms = form.field(
            "terms",
            initialValue: false,
            rules: [.accepted("Accept the terms to create an account.")],
            focusable: false
        )
    }

    var welcomeMessage: String {
        "Welcome aboard, @\(username.value)!"
    }

    func createAccount() async throws {
        try await service.createAccount(username: username.value, email: email.value)
    }

    /// Fills the form for a screenshot scene, as a person would: typing, leaving fields, and
    /// submitting.
    func prepare(for scene: ScreenshotScene) async {
        switch scene {
        case .signup:
            username.value = "halilozel"
            await username.waitForPendingCheck()
            email.value = "halil@example"
            email.markTouched()
            password.value = "Sunset-2026!"
            password.markTouched()
            confirm.value = "Sunset-2025!"
            confirm.markTouched()
        case .checking:
            email.value = "halil@example.com"
            email.markTouched()
            password.value = "Sunset-2026!"
            password.markTouched()
            username.value = "halil.ozel"
            // Wait for the debounce to pass and the check to start (at most 10 seconds).
            var waited = 0
            while username.asyncState != .checking && waited < 100 {
                try? await Task.sleep(for: .milliseconds(100))
                waited += 1
            }
        case .welcome:
            username.value = "halilozel"
            email.value = "halil@example.com"
            password.value = "Sunset-2026!"
            confirm.value = "Sunset-2026!"
            terms.value = true
            await form.submit(successMessage: welcomeMessage) {
                try await createAccount()
            }
        case .checkout:
            break
        }
    }
}

struct SignUpScreen: View {
    let scene: ScreenshotScene?
    @State private var model: SignUpModel
    @State private var isPrepared = false
    @FocusState private var focus: FieldID?

    init(scene: ScreenshotScene?) {
        self.scene = scene
        _model = State(initialValue: SignUpModel(service: scene?.accountService ?? AccountService()))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Pick a username and we'll check it's free while you type.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        FormCard {
                            ValidatedTextField(
                                "Username",
                                field: model.username,
                                prompt: "yourname",
                                hint: "3 to 20 lowercase letters, numbers, dots or underscores.",
                                kind: .username,
                                focus: $focus
                            )
                            ValidatedTextField("Email", field: model.email, prompt: "you@example.com", kind: .email, focus: $focus)
                            VStack(alignment: .leading, spacing: 8) {
                                ValidatedTextField(
                                    "Password",
                                    field: model.password,
                                    prompt: "At least 8 characters",
                                    kind: .newPassword,
                                    focus: $focus
                                )
                                PasswordStrengthMeter(password: model.password.value)
                            }
                            ValidatedTextField(
                                "Confirm password",
                                field: model.confirm,
                                prompt: "Repeat your password",
                                kind: .newPassword,
                                focus: $focus
                            )
                            Divider()
                            TermsToggle(field: model.terms)
                        }

                        SubmitButton(
                            "Create account",
                            form: model.form,
                            submittingTitle: "Creating account…",
                            successTitle: "Account created",
                            successMessage: model.welcomeMessage,
                            action: { try await model.createAccount() },
                            onInvalid: { firstInvalid in focus = firstInvalid }
                        )
                        .id("submit")
                    }
                    .padding(16)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .background(Color(.systemGroupedBackground))
                .scrollDismissesKeyboard(.interactively)
                .formNavigationBar("Create Account")
                .formKeyboardToolbar($focus, form: model.form)
                .task {
                    guard let scene, !isPrepared else { return }
                    await model.prepare(for: scene)
                    isPrepared = true
                }
                .onChange(of: isPrepared) { _, isReady in
                    // The welcome scene shows the button's success state at the bottom.
                    if isReady && scene == .welcome {
                        proxy.scrollTo("submit", anchor: .bottom)
                    }
                }
                .signalsScreenshotReady(scene, when: isPrepared)
            }
        }
    }
}

/// The terms toggle, with its error under it after a submit attempt.
struct TermsToggle: View {
    @Bindable var field: FormField<Bool>

    var body: some View {
        ValidatedField(field) {
            Toggle(isOn: $field.value) {
                Text("I agree to the Terms of Service and the Privacy Policy.")
                    .font(.subheadline)
            }
        }
    }
}
