<p align="center">
  <img src="docs/banner.svg" alt="FormKit: validated forms for SwiftUI on iPhone and iPad, with a sign-up form showing an available username, an email error and a strong password" width="100%">
</p>

<p align="center">
  <a href="https://github.com/halilozel1903/FormKit/actions/workflows/ci.yml"><img src="https://github.com/halilozel1903/FormKit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6.2%2B-F05138?logo=swift&logoColor=white" alt="Swift 6.2 or newer">
  <img src="https://img.shields.io/badge/iOS-17%2B-000000?logo=apple" alt="iOS 17+">
  <img src="https://img.shields.io/badge/iPadOS-17%2B-000000?logo=apple" alt="iPadOS 17+">
  <img src="https://img.shields.io/badge/SwiftUI-Observation-5550DB" alt="SwiftUI with Observation">
  <img src="https://img.shields.io/badge/SPM-compatible-brightgreen" alt="Swift Package Manager">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

**FormKit** brings validated forms to SwiftUI on **iPhone and iPad**: composable rules, inline errors that appear when you want them to (while typing, when leaving a field, or on submit), focus chaining with **Next** and **Done** on the keyboard, asynchronous checks such as username availability with debounce and a spinner, and a submit button that walks through *validating*, *submitting*, *success* and *failure*. Built on Observation and Swift 6 strict concurrency, with no dependencies.

```swift
import FormKit
import SwiftUI

@MainActor
final class SignUpModel {
    let form: FormState
    let username: FormField<String>
    let email: FormField<String>
    let password: FormField<String>
    let confirm: FormField<String>

    init(api: AccountAPI) {
        let form = FormState(errorPolicy: .onBlur)
        self.form = form
        username = form.field("username", initialValue: "",
            rules: [.required(), .minLength(3)],
            asyncRule: AsyncValidationRule { name in
                try await api.isAvailable(name) ? .valid("@\(name) is available") : .invalid("That name is taken.")
            })
        email = form.field("email", initialValue: "", rules: [.required(), .email()])
        password = form.field("password", initialValue: "", rules: [.required(), .minLength(8)])
        confirm = form.field("confirm", initialValue: "", rules: [.matches("password", message: "Passwords don't match.")])
        self.api = api
    }

    private let api: AccountAPI

    func createAccount() async throws {
        try await api.signUp(username: username.value, email: email.value, password: password.value)
    }
}

struct SignUpView: View {
    @State private var model = SignUpModel(api: .live)
    @FocusState private var focus: FieldID?

    var body: some View {
        VStack(spacing: 16) {
            ValidatedTextField("Username", field: model.username, kind: .username, focus: $focus)
            ValidatedTextField("Email", field: model.email, kind: .email, focus: $focus)
            ValidatedTextField("Password", field: model.password, kind: .newPassword, focus: $focus)
            ValidatedTextField("Confirm password", field: model.confirm, kind: .newPassword, focus: $focus)
            SubmitButton("Create account", form: model.form) {
                try await model.createAccount()
            } onInvalid: { firstInvalid in
                focus = firstInvalid
            }
        }
        .formKeyboardToolbar($focus, form: model.form)
    }
}
```

## Screenshots

Captured by CI from the example app on an iPhone and an iPad simulator. Each scene fills the real form the way typing does, waits for the real asynchronous checks, and is captured with no field focused, so no keyboard is on screen.

| Errors and a valid field | Async check running | Submitted |
| :---: | :---: | :---: |
| <img src="docs/screenshots/iphone-signup.png" alt="iPhone: the Create Account form with the username halilozel marked available with a green checkmark, the email halil@example showing the error Enter a valid email address, a strong password with a full strength meter, and a password confirmation showing Passwords don't match" width="250"> | <img src="docs/screenshots/iphone-checking.png" alt="iPhone: the username halil.ozel with a spinner and Checking availability… under it, while the email and password fields already show green checkmarks" width="250"> | <img src="docs/screenshots/iphone-welcome.png" alt="iPhone: every field valid with green checkmarks, the terms accepted, and a green Account created button with Welcome aboard, @halilozel! under it" width="250"> |

<img src="docs/screenshots/ipad-checkout.png" alt="iPad: a two-column checkout with contact and shipping cards on the left, all valid, and payment and order summary cards on the right; the card number shows This card number isn't valid, the security code shows Enter the 3 or 4 digit code, the promo code SAVE10 is applied for 10% off, and under the Pay $133.20 button it says Fix 2 fields to continue" width="100%">

## Features

- **Composable rules**: `required`, `email`, `minLength`, `maxLength`, `regex`, `digits`, `containsDigit`, `mixedCase`, `url`, `cardNumber` (Luhn), `cardExpiry`, `passwordStrength`, `matches` another field, `range`, `atLeast`, `atMost`, `accepted`, `selected`, `notOneOf` and `custom`. Rules are an array; the first one that fails gives the error. `when(_:)` makes a rule conditional and `message(_:)` rewords it.
- **Inline errors on your terms**: `ErrorDisplayPolicy` shows an error `.onChange` (while typing), `.onBlur` (after leaving the field) or `.onSubmit`, per form or per field. Every error shows after the first submit attempt, and `revealError()` shows one at any time.
- **Focus chaining**: pass a `@FocusState` binding and the return key reads **Next** until the last field, which reads **Done**. `formKeyboardToolbar` adds previous and next arrows and Done above the keyboard, for number pads that have no return key. After a failed submit, focus can jump to `form.firstInvalidField`.
- **Asynchronous checks**: `AsyncValidationRule` runs only once every synchronous rule passes, waits for a debounce after the last edit, ignores answers for values that have since changed, shows a spinner and a "Checking…" line, and reports thrown errors as a failed check. Submitting runs the check right away instead of waiting.
- **A submit state**: `FormState.submit` validates every field (async checks included), runs your action only when all pass, and moves `submitState` through `.validating`, `.invalid(errorCount:)`, `.submitting`, `.success(message:)` and `.failure(message:)`. A second tap while busy is ignored. `SubmitButton` shows all of it.
- **Input formatting**: `InputFormat.cardNumber` (`4242 4242 4242 4242`), `cardExpiry` (`12/28`), `digits(maxLength:)`, `username` and `uppercased`, applied to every value a field receives.
- **Keyboard and AutoFill**: `FieldKind` sets the keyboard type, text content type, capitalization, autocorrection and secure entry (with a show/hide button) for names, emails, usernames, new passwords, phone numbers, addresses, card numbers and more.
- **Accessibility**: each field's title is its label and its error or status its hint; errors read as "Error: …"; the strength meter has a value; the submit button announces "Fix 2 fields to continue", failures and success with VoiceOver.
- **Testable and Swift 6 ready**: the rules are `Sendable` values and the state is `@MainActor` and `@Observable`. The package is tested with Swift Testing on macOS and on an iOS simulator.

## API

| Type | What it is |
| --- | --- |
| `ValidationRule<Value>` | A synchronous check answering an error message or `nil`. Built-ins listed above, or `ValidationRule { value, context in … }` |
| `AsyncValidationRule<Value>` | An async check answering `.valid(message)` or `.invalid(message)`, with `debounce`, `checkingMessage` and `failureMessage` |
| `FormField<Value>` | One field: `value`, `rules`, `asyncRule`, `policy`, `isDirty`, `isTouched`, `error`, `visibleError`, `isValid`, `isVisiblyValid`, `asyncState`, `validate()`, `reset()` |
| `FormState` | The form: `field(_:initialValue:…)`, `errorPolicy`, `submitState`, `isValid`, `isChecking`, `invalidFields`, `firstInvalidField`, `nextField(after:)`, `submit(successMessage:_:)`, `validate()`, `reset()` |
| `ErrorDisplayPolicy` | `.onChange`, `.onBlur`, `.onSubmit` |
| `SubmitState` | `.idle`, `.validating`, `.invalid(errorCount:)`, `.submitting`, `.success(message:)`, `.failure(message:)` |
| `AsyncValidationState` | `.idle`, `.pending`, `.checking`, `.valid(_)`, `.invalid(_)`, `.failed(_)` |
| `FieldID` | A field's id, written as a string literal; the type of your `@FocusState` |
| `ValidationContext` | Every field value by id, handed to each rule |
| `PasswordStrength` | `.empty`, `.weak`, `.fair`, `.good`, `.strong`, from length and character kinds |
| `InputFormat` | Formatters for card numbers, expiry dates, digits, usernames and codes |
| `ValidatedTextField` | Title, input, status icon and message, with focus chaining |
| `ValidatedField` | Wraps a toggle, picker or any control and shows its field's message |
| `SubmitButton` | A full-width button showing the submit state |
| `FieldMessage`, `ValidationStatusIcon`, `PasswordStrengthMeter` | The parts, for your own layouts |
| `formKeyboardToolbar(_:form:)` | Previous, next and Done above the keyboard |

## Installation

In Xcode choose **File › Add Package Dependencies…** and enter:

```
https://github.com/halilozel1903/FormKit
```

Or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/halilozel1903/FormKit", from: "1.1.0")
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "FormKit", package: "FormKit"),
    ])
]
```

## Usage

### Fields and rules

Create fields through a `FormState` so they share its policy, focus order and context. Keep them in a `@MainActor` class that your view holds in `@State`:

```swift
@MainActor
final class ProfileModel {
    let form: FormState
    let name: FormField<String>
    let website: FormField<String>
    let age: FormField<Int>
    let newsletter: FormField<Bool>

    init() {
        // A local constant: `self.form` can't be read before every property is set.
        let form = FormState(errorPolicy: .onBlur)
        self.form = form
        name = form.field("name", initialValue: "", rules: [.required("Enter your name."), .maxLength(40)])
        website = form.field("website", initialValue: "", rules: [.url()])               // optional, but must be a URL
        age = form.field("age", initialValue: 18, rules: [.range(13...120, message: "Enter an age from 13 to 120.")])
        newsletter = form.field("newsletter", initialValue: false, focusable: false)     // toggles skip focus chaining
    }
}
```

Format rules such as `email`, `minLength`, `regex` and `url` accept an empty string, so a field is optional until you add `.required()`. Write patterns as raw strings: `.regex(#"\d{5}"#, message: "Enter a 5-digit ZIP code.")`.

### Rules that look at other fields

Every rule receives a `ValidationContext` with the values of the whole form:

```swift
confirm = form.field("confirm", initialValue: "", rules: [
    .required("Repeat your password."),
    .matches("password", message: "Passwords don't match."),
])

let vatNumber = form.field("vat", initialValue: "", rules: [
    ValidationRule<String>.required("Enter your VAT number.")
        .when { _, context in context.value(of: "isBusiness", as: Bool.self) == true },
])

let endDate = form.field("end", initialValue: Date(), rules: [
    ValidationRule { end, context in
        guard let start = context.value(of: "start", as: Date.self) else { return nil }
        return end > start ? nil : "The end must be after the start."
    },
])
```

Because fields are observable, the confirmation's error updates as soon as the password changes.

### When errors show

```swift
let form = FormState(errorPolicy: .onBlur)        // the default for every field
let username = form.field("username", initialValue: "", rules: [.minLength(3)], policy: .onChange)  // this one while typing

username.visibleError     // the error to show now, or nil
username.error            // the error whether shown or not
username.isVisiblyValid   // show a checkmark
username.revealError()    // show it now, whatever the policy
form.revealErrors()       // show every error, as after a submit attempt
```

| Policy | Shows the error |
| --- | --- |
| `.onChange` | once the value has been edited |
| `.onBlur` | once the field lost focus (`ValidatedTextField` reports focus for you, or call `markTouched()`) |
| `.onSubmit` | only after a submit attempt |

An asynchronous answer such as "That name is taken" shows as soon as it arrives under `.onChange` and `.onBlur`, since the person is waiting for it.

### Focus chaining

```swift
@FocusState private var focus: FieldID?

ValidatedTextField("Email", field: model.email, kind: .email, focus: $focus)          // return key: Next
ValidatedTextField("Password", field: model.password, kind: .password, focus: $focus) {
    Task { await submit() }                                                           // return key: Done
}
```

Focus moves in the order the fields were created, skipping fields created with `focusable: false`. Set `form.focusOrder = ["email", "password"]` to choose another order, and add `.formKeyboardToolbar($focus, form: model.form)` for arrows and Done above number pads.

### Asynchronous checks

```swift
username = form.field(
    "username",
    initialValue: "",
    rules: [.required(), .minLength(3)],
    asyncRule: AsyncValidationRule(
        debounce: .milliseconds(500),
        checkingMessage: "Checking availability…",
        failureMessage: "Couldn't check right now."
    ) { name in
        try await api.isAvailable(name) ? .valid("@\(name) is available") : .invalid("@\(name) is taken.")
    },
    format: InputFormat.username
)

username.asyncState      // .pending, .checking, .valid("@halil is available"), .invalid(…), .failed(…)
username.isChecking      // show a spinner (ValidatedTextField does)
await username.validate()            // check now, without the debounce
await username.waitForPendingCheck() // in tests
```

The check starts only when every synchronous rule passes, waits for the debounce after the last edit, and is cancelled when the value changes again; an answer for an old value is dropped. A field whose check has not passed for its current value is not valid, so the form won't submit.

### Submitting

`SubmitButton` covers the usual case. To drive your own UI, call `submit` and read `submitState`:

```swift
let succeeded = await model.form.submit(successMessage: "Welcome aboard!") {
    try await api.signUp(model.request)          // runs only when every field is valid
}

switch model.form.submitState {
case .idle: break
case .validating: break                          // async checks running
case .invalid(let errorCount): print("Fix \(errorCount) fields")
case .submitting: break
case .success(let message): print(message ?? "Done")
case .failure(let message): print(message)       // the error's errorDescription
}

if !succeeded { focus = model.form.firstInvalidField }
```

Editing any field after a finished submission puts the state back to `.idle`. `form.reset()` clears everything.

### Other controls

`ValidatedField` adds the message under any control:

```swift
struct TermsToggle: View {
    @Bindable var field: FormField<Bool>

    var body: some View {
        ValidatedField(field) {
            Toggle("I agree to the Terms of Service", isOn: $field.value)
        }
    }
}
```

### Formatting input

```swift
let card = form.field("card", initialValue: "", rules: [.required(), .cardNumber()], format: InputFormat.cardNumber)
let expiry = form.field("expiry", initialValue: "", rules: [.cardExpiry()], format: InputFormat.cardExpiry)
let cvc = form.field("cvc", initialValue: "", rules: [.regex(#"\d{3,4}"#, message: "Enter the 3 or 4 digit code.")],
                     format: InputFormat.digits(maxLength: 4))

card.value = "4242424242424242"   // "4242 4242 4242 4242"
expiry.value = "1228"             // "12/28"
```

### Testing your forms

Everything works without a view, so form logic is easy to test:

```swift
@MainActor
@Test func confirmationMustMatch() async {
    let model = SignUpModel(api: .stub)
    model.password.value = "Sunset-2026!"
    model.confirm.value = "Sunset-2025!"
    #expect(model.confirm.error == "Passwords don't match.")

    let submitted = await model.form.submit {}
    #expect(!submitted)
    #expect(model.form.firstInvalidField == "username")
}
```

## Example app

The `Example` folder contains a demo app with two tabs:

- **Sign up** (made for iPhone): username with a live availability check (try `admin` or `halil`, which are taken), email, password with a strength meter, confirmation, and a terms toggle, with errors shown when you leave a field.
- **Checkout** (two columns on iPad, one on iPhone): contact, shipping address with a country menu, payment with formatted card number, expiry and security code, an optional promo code checked asynchronously (try `SAVE10`), and the order summary with the pay button. The card `4000 0000 0000 0002` is always declined, to show the failure state.

The project uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) so no project file has to live in the repo:

```bash
brew install xcodegen
cd Example && xcodegen generate
open FormKitDemo.xcodeproj
```

Run `FormKitDemo` on an iPhone or iPad simulator. Launch with `-screenshot signup|checking|welcome` (iPhone) or `-screenshot checkout` (iPad) to open a fixed scene, as CI does for the screenshots above.

## Requirements

- Xcode 26 or later (Swift 6.2 or newer); built and tested with Xcode 27 and Swift 6.4
- iOS 17+ and iPadOS 17+ (macOS 14+ for running the tests)

## Contributing

Issues and pull requests are welcome. Please run the tests before opening a PR:

```bash
swift test
bash scripts/test.sh iOS
```

## License

FormKit is available under the MIT license. See [LICENSE](LICENSE).
