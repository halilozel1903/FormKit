import SwiftUI

extension View {
    /// Adds previous and next arrows and a Done button above the keyboard, moving through the
    /// focusable fields of `form` in focus order. Number pads have no return key, so this is how
    /// people leave a card number or a postal code field. iOS and iPadOS only; elsewhere it does
    /// nothing.
    ///
    /// ```swift
    /// ScrollView { … }
    ///     .formKeyboardToolbar($focus, form: model.form)
    /// ```
    public func formKeyboardToolbar(_ focus: FocusState<FieldID?>.Binding, form: FormState) -> some View {
        modifier(FormKeyboardToolbar(focus: focus, form: form))
    }
}

struct FormKeyboardToolbar: ViewModifier {
    let focus: FocusState<FieldID?>.Binding
    let form: FormState

    func body(content: Content) -> some View {
        #if os(iOS)
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button {
                    focus.wrappedValue = previous
                } label: {
                    Image(systemName: "chevron.up")
                }
                .disabled(previous == nil)
                .accessibilityLabel(Text("Previous field"))

                Button {
                    focus.wrappedValue = next
                } label: {
                    Image(systemName: "chevron.down")
                }
                .disabled(next == nil)
                .accessibilityLabel(Text("Next field"))

                Spacer()

                Button {
                    focus.wrappedValue = nil
                } label: {
                    Text("Done").fontWeight(.semibold)
                }
            }
        }
        #else
        content
        #endif
    }

    private var previous: FieldID? {
        focus.wrappedValue.flatMap { form.previousField(before: $0) }
    }

    private var next: FieldID? {
        focus.wrappedValue.flatMap { form.nextField(after: $0) }
    }
}
