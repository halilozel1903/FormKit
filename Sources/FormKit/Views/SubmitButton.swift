import SwiftUI

/// A full-width button that submits a ``FormState`` and shows where the submission stands:
/// a spinner while validating and submitting, a checkmark on success, and under the button the
/// number of fields to fix or the failure message. VoiceOver announces each outcome.
///
/// ```swift
/// SubmitButton("Create account", form: model.form, successTitle: "Account created") {
///     try await api.signUp(model.request)
/// } onInvalid: { firstInvalid in
///     focus = firstInvalid
/// }
/// ```
public struct SubmitButton: View {
    private let title: String
    private let form: FormState
    private let submittingTitle: String
    private let successTitle: String?
    private let successMessage: String?
    private let action: @MainActor () async throws -> Void
    private let onInvalid: (@MainActor (FieldID?) -> Void)?

    /// - Parameters:
    ///   - title: The button title.
    ///   - form: The form to validate and submit.
    ///   - submittingTitle: The title while `action` runs.
    ///   - successTitle: The title after `action` succeeded; `nil` keeps `title`.
    ///   - successMessage: The message stored in ``SubmitState/success(message:)`` and shown
    ///     under the button.
    ///   - action: The work to do once every field is valid. Throw to report a failure.
    ///   - onInvalid: Called with the first invalid field when validation fails, to move focus.
    public init(
        _ title: String,
        form: FormState,
        submittingTitle: String = "Submitting…",
        successTitle: String? = nil,
        successMessage: String? = nil,
        action: @escaping @MainActor () async throws -> Void,
        onInvalid: (@MainActor (FieldID?) -> Void)? = nil
    ) {
        self.title = title
        self.form = form
        self.submittingTitle = submittingTitle
        self.successTitle = successTitle
        self.successMessage = successMessage
        self.action = action
        self.onInvalid = onInvalid
    }

    public var body: some View {
        VStack(spacing: 10) {
            Button {
                submit()
            } label: {
                label
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 28)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(form.submitState.isSuccess ? Color.green : nil)
            .allowsHitTesting(!form.submitState.isBusy)
            .accessibilityValue(Text(accessibilityValue))

            statusLine
        }
        .animation(.snappy, value: form.submitState)
        .onChange(of: form.submitState) { _, state in
            announce(state)
        }
    }

    // MARK: Parts

    @ViewBuilder
    private var label: some View {
        switch form.submitState {
        case .validating:
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text("Checking…")
            }
        case .submitting:
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text(submittingTitle)
            }
        case .success:
            Label {
                Text(successTitle ?? title)
            } icon: {
                Image(systemName: "checkmark.circle.fill")
            }
        case .idle, .invalid, .failure:
            Text(title)
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        switch form.submitState {
        case .invalid:
            if let message = form.submitState.message {
                status(message, systemImage: "exclamationmark.circle.fill", color: .red)
            }
        case let .failure(message):
            status(message, systemImage: "xmark.octagon.fill", color: .red)
        case let .success(message):
            if let message {
                status(message, systemImage: "checkmark.seal.fill", color: .green)
            }
        case .idle, .validating, .submitting:
            EmptyView()
        }
    }

    private func status(_ message: String, systemImage: String, color: Color) -> some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(color)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .transition(.opacity)
    }

    private var accessibilityValue: String {
        switch form.submitState {
        case .idle: ""
        case .validating: "Checking"
        case .submitting: submittingTitle
        case .invalid, .failure, .success: form.submitState.message ?? ""
        }
    }

    // MARK: Actions

    private func submit() {
        Task {
            let succeeded = await form.submit(successMessage: successMessage, action)
            if !succeeded, case .invalid = form.submitState {
                onInvalid?(form.firstInvalidField)
            }
        }
    }

    private func announce(_ state: SubmitState) {
        guard let message = state.message, !message.isEmpty else { return }
        AccessibilityNotification.Announcement(AttributedString(message)).post()
    }
}
