import SwiftUI

/// The line under a field: its visible error, "Checking…" while an asynchronous check runs, the
/// check's success message, or a hint.
public struct FieldMessage<Value: Equatable & Sendable>: View {
    private let field: FormField<Value>
    private let hint: String?

    public init(_ field: FormField<Value>, hint: String? = nil) {
        self.field = field
        self.hint = hint
    }

    public var body: some View {
        Group {
            if let error = field.visibleError {
                Label {
                    Text(error)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .foregroundStyle(.red)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Error: \(error)"))
            } else if field.isChecking, let checking = field.asyncRule?.checkingMessage {
                Text(checking)
                    .foregroundStyle(.secondary)
            } else if let success = field.successMessage {
                Label {
                    Text(success)
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                }
                .foregroundStyle(.green)
            } else if let hint {
                Text(hint)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .transition(.opacity)
    }
}

/// The icon at the end of a field: a spinner while an asynchronous check runs, an exclamation
/// mark when an error shows, a checkmark when the field shows that it is valid, else nothing.
public struct ValidationStatusIcon<Value: Equatable & Sendable>: View {
    private let field: FormField<Value>

    public init(_ field: FormField<Value>) {
        self.field = field
    }

    public var body: some View {
        Group {
            if field.isChecking {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(Text("Checking"))
            } else if field.visibleError != nil {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)
            } else if field.isVisiblyValid {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel(Text("Valid"))
            }
        }
        .imageScale(.medium)
        .transition(.scale.combined(with: .opacity))
    }
}

/// Wraps any control (a toggle, a picker, a stepper) bound to a ``FormField`` and shows the
/// field's message under it.
///
/// ```swift
/// ValidatedField(model.terms) {
///     Toggle("I agree to the Terms of Service", isOn: $model.terms.value)
/// }
/// ```
public struct ValidatedField<Value: Equatable & Sendable, Content: View>: View {
    private let field: FormField<Value>
    private let hint: String?
    private let content: Content

    public init(_ field: FormField<Value>, hint: String? = nil, @ViewBuilder content: () -> Content) {
        self.field = field
        self.hint = hint
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            content
            FieldMessage(field, hint: hint)
        }
        .accessibilityElement(children: .contain)
        .animation(.easeOut(duration: 0.2), value: field.visibleError)
    }
}
