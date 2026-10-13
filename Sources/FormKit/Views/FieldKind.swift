import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What a text field holds, which sets its keyboard, AutoFill content type, capitalization,
/// autocorrection and whether it hides what is typed.
public enum FieldKind: Sendable, Hashable, CaseIterable {
    case text
    case name
    case givenName
    case familyName
    case email
    case username
    case password
    case newPassword
    case phone
    case number
    case decimal
    case streetAddress
    case city
    case postalCode
    case creditCardNumber
    case cardExpiry
    case cardSecurityCode
    case oneTimeCode
    case url

    /// Whether the field hides what is typed (with a button to show it).
    public var isSecure: Bool {
        switch self {
        case .password, .newPassword: true
        default: false
        }
    }

    #if os(iOS)
    var keyboardType: UIKeyboardType {
        switch self {
        case .email: .emailAddress
        case .username: .asciiCapable
        case .phone: .phonePad
        case .number, .creditCardNumber, .cardExpiry, .cardSecurityCode, .oneTimeCode: .numberPad
        case .decimal: .decimalPad
        case .postalCode: .numbersAndPunctuation
        case .url: .URL
        case .text, .name, .givenName, .familyName, .password, .newPassword, .streetAddress, .city: .default
        }
    }

    var contentType: UITextContentType? {
        switch self {
        case .name: .name
        case .givenName: .givenName
        case .familyName: .familyName
        case .email: .emailAddress
        case .username: .username
        case .password: .password
        case .newPassword: .newPassword
        case .phone: .telephoneNumber
        case .streetAddress: .fullStreetAddress
        case .city: .addressCity
        case .postalCode: .postalCode
        case .creditCardNumber: .creditCardNumber
        case .oneTimeCode: .oneTimeCode
        case .url: .URL
        case .text, .number, .decimal, .cardExpiry, .cardSecurityCode: nil
        }
    }

    var autocapitalization: TextInputAutocapitalization {
        switch self {
        case .name, .givenName, .familyName, .streetAddress, .city: .words
        case .text: .sentences
        case .postalCode: .characters
        default: .never
        }
    }
    #endif
}

extension View {
    /// Applies the keyboard and AutoFill settings of `kind` (iOS and iPadOS only).
    @ViewBuilder
    func fieldKind(_ kind: FieldKind) -> some View {
        #if os(iOS)
        self
            .keyboardType(kind.keyboardType)
            .textContentType(kind.contentType)
            .textInputAutocapitalization(kind.autocapitalization)
            .autocorrectionDisabled(kind != .text)
        #else
        self
        #endif
    }
}
