import SwiftUI

/// A text field bound to a ``FormField``: a title, the input, a status icon (a spinner while an
/// asynchronous check runs, a checkmark when valid, an exclamation mark on error) and the
/// message underneath.
///
/// Pass a `@FocusState` binding to chain focus: the keyboard's return key reads **Next** and
/// moves to the next field of the form, and **Done** on the last one. Losing focus marks the
/// field touched, which is when ``ErrorDisplayPolicy/onBlur`` shows its error.
///
/// ```swift
/// @FocusState private var focus: FieldID?
///
/// ValidatedTextField("Email", field: model.email, prompt: "you@example.com", kind: .email, focus: $focus)
/// ValidatedTextField("Password", field: model.password, kind: .newPassword, focus: $focus) {
///     Task { await model.submit() }   // Done on the last field
/// }
/// ```
public struct ValidatedTextField: View {
    @Bindable private var field: FormField<String>
    private let title: String
    private let prompt: String?
    private let hint: String?
    private let kind: FieldKind
    private let focus: FocusState<FieldID?>.Binding?
    private let onDone: (() -> Void)?

    @FocusState private var isLocallyFocused: Bool
    @State private var showsSecureText = false

    /// - Parameters:
    ///   - title: The label shown above the field, also its accessibility label.
    ///   - field: The field holding the value and its rules.
    ///   - prompt: Placeholder text shown while the field is empty.
    ///   - hint: A note shown under the field while there is no error to show.
    ///   - kind: Sets the keyboard, AutoFill and secure entry.
    ///   - focus: The form's focus state, for Next and Done on the keyboard.
    ///   - onDone: Called when the return key is pressed on the last field.
    public init(
        _ title: String,
        field: FormField<String>,
        prompt: String? = nil,
        hint: String? = nil,
        kind: FieldKind = .text,
        focus: FocusState<FieldID?>.Binding? = nil,
        onDone: (() -> Void)? = nil
    ) {
        self.title = title
        self._field = Bindable(field)
        self.prompt = prompt
        self.hint = hint
        self.kind = kind
        self.focus = focus
        self.onDone = onDone
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            HStack(spacing: 8) {
                trackingFocus(input)
                ValidationStatusIcon(field)
                if kind.isSecure {
                    revealButton
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(.fill.tertiary, in: shape)
            .overlay {
                shape.strokeBorder(borderStyle, lineWidth: field.isFocused || field.visibleError != nil ? 1.5 : 1)
            }

            FieldMessage(field, hint: hint)
        }
        .animation(.easeOut(duration: 0.2), value: field.visibleError)
        .animation(.easeOut(duration: 0.2), value: field.asyncState)
    }

    // MARK: Parts

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
    }

    private var borderStyle: AnyShapeStyle {
        if field.visibleError != nil { return AnyShapeStyle(Color.red) }
        if field.isFocused { return AnyShapeStyle(.tint) }
        if field.isVisiblyValid { return AnyShapeStyle(Color.green.opacity(0.6)) }
        return AnyShapeStyle(Color.clear)
    }

    private var nextField: FieldID? {
        field.form?.nextField(after: field.id)
    }

    @ViewBuilder
    private var input: some View {
        Group {
            if kind.isSecure && !showsSecureText {
                SecureField(title, text: $field.value, prompt: prompt.map { Text($0) })
            } else {
                TextField(title, text: $field.value, prompt: prompt.map { Text($0) })
            }
        }
        .textFieldStyle(.plain)
        .fieldKind(kind)
        .submitLabel(nextField == nil ? .done : .next)
        .onSubmit { moveFocusForward() }
        .accessibilityLabel(title)
        .accessibilityHint(Text(accessibilityHint))
    }

    private var revealButton: some View {
        Button {
            showsSecureText.toggle()
        } label: {
            Image(systemName: showsSecureText ? "eye.slash" : "eye")
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(revealButtonLabel))
    }

    private var revealButtonLabel: String {
        showsSecureText ? "Hide \(title)" : "Show \(title)"
    }

    private var accessibilityHint: String {
        if let error = field.visibleError { return error }
        if field.isChecking, let checking = field.asyncRule?.checkingMessage { return checking }
        if let success = field.successMessage { return success }
        return hint ?? ""
    }

    // MARK: Focus

    @ViewBuilder
    private func trackingFocus<Content: View>(_ content: Content) -> some View {
        if let focus {
            content
                .focused(focus, equals: field.id)
                .onChange(of: focus.wrappedValue == field.id) { _, isFocused in
                    field.focusChanged(isFocused)
                }
        } else {
            content
                .focused($isLocallyFocused)
                .onChange(of: isLocallyFocused) { _, isFocused in
                    field.focusChanged(isFocused)
                }
        }
    }

    private func moveFocusForward() {
        guard let focus else {
            isLocallyFocused = false
            if nextField == nil { onDone?() }
            return
        }
        if let nextField {
            focus.wrappedValue = nextField
        } else {
            focus.wrappedValue = nil
            onDone?()
        }
    }
}
