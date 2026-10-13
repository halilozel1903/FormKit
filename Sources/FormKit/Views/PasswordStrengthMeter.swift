import SwiftUI

/// Four bars and a word ("Weak", "Fair", "Good", "Strong") for a password's
/// ``PasswordStrength``.
///
/// ```swift
/// PasswordStrengthMeter(password: model.password.value)
/// ```
public struct PasswordStrengthMeter: View {
    private let strength: PasswordStrength

    public init(password: String) {
        self.strength = PasswordStrength(evaluating: password)
    }

    public init(strength: PasswordStrength) {
        self.strength = strength
    }

    public var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .fill(index < strength.filledBars ? color : Color.secondary.opacity(0.2))
                        .frame(height: 4)
                }
            }
            Text(strength == .empty ? "" : strength.description)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .frame(minWidth: 48, alignment: .trailing)
        }
        .animation(.easeOut(duration: 0.2), value: strength)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Password strength"))
        .accessibilityValue(Text(strength.description))
    }

    private var color: Color {
        switch strength {
        case .empty: .secondary
        case .weak: .red
        case .fair: .orange
        case .good: .teal
        case .strong: .green
        }
    }
}
