import FormKit
import SwiftUI

/// The checkout form's fields and rules.
@MainActor
final class CheckoutModel {
    let form: FormState
    let fullName: FormField<String>
    let email: FormField<String>
    let street: FormField<String>
    let city: FormField<String>
    let postalCode: FormField<String>
    let country: FormField<String>
    let cardName: FormField<String>
    let cardNumber: FormField<String>
    let expiry: FormField<String>
    let securityCode: FormField<String>
    let promoCode: FormField<String>
    let items = OrderItem.sample
    private let service: CheckoutService

    static let countries = ["United States", "Canada", "United Kingdom", "Germany", "Netherlands", "Türkiye"]

    init(service: CheckoutService = CheckoutService()) {
        let form = FormState(errorPolicy: .onBlur)
        self.form = form
        self.service = service

        fullName = form.field("fullName", initialValue: "", rules: [.required("Enter your full name.")])
        email = form.field("checkoutEmail", initialValue: "", rules: [.required("Enter your email address."), .email()])
        street = form.field("street", initialValue: "", rules: [.required("Enter a street address.")])
        city = form.field("city", initialValue: "", rules: [.required("Enter a city.")])
        postalCode = form.field(
            "postalCode",
            initialValue: "",
            rules: [
                .required("Enter a postal code."),
                .regex(#"[A-Z0-9][A-Z0-9 \-]{2,9}"#, message: "Enter a valid postal code."),
            ],
            format: InputFormat.uppercased
        )
        country = form.field(
            "country",
            initialValue: "United States",
            rules: [.required("Choose a country.")],
            focusable: false
        )
        cardName = form.field("cardName", initialValue: "", rules: [.required("Enter the name on the card.")])
        cardNumber = form.field(
            "cardNumber",
            initialValue: "",
            rules: [.required("Enter your card number."), .cardNumber("This card number isn't valid.")],
            format: InputFormat.cardNumber
        )
        expiry = form.field(
            "expiry",
            initialValue: "",
            rules: [.required("Enter the expiry date."), .cardExpiry("Use a future date as MM/YY.")],
            format: InputFormat.cardExpiry
        )
        securityCode = form.field(
            "securityCode",
            initialValue: "",
            rules: [.required("Enter the security code."), .regex(#"\d{3,4}"#, message: "Enter the 3 or 4 digit code.")],
            format: InputFormat.digits(maxLength: 4)
        )
        promoCode = form.field(
            "promoCode",
            initialValue: "",
            asyncRule: AsyncValidationRule(debounce: .milliseconds(600), checkingMessage: "Checking code…") { code in
                guard !code.isEmpty else { return .valid(nil) }
                guard let percent = try await service.discount(forPromoCode: code) else {
                    return .invalid("This code isn't valid.")
                }
                return .valid("\(code) applied: \(percent)% off")
            },
            policy: .onChange,
            format: InputFormat.uppercased
        )
    }

    // MARK: Order

    var subtotal: Double {
        items.reduce(0) { $0 + $1.price }
    }

    var discountPercent: Int {
        guard promoCode.asyncState.isValid else { return 0 }
        return CheckoutService.promoCodes[promoCode.value] ?? 0
    }

    var discount: Double {
        (subtotal * Double(discountPercent) / 100 * 100).rounded() / 100
    }

    var total: Double {
        subtotal - discount
    }

    func pay() async throws {
        try await service.pay(amount: total, cardNumber: cardNumber.value)
    }

    /// Fills the form for a screenshot scene: an address, a promo code, and a card with two
    /// mistakes, then a submit attempt.
    func prepare(for scene: ScreenshotScene) async {
        guard scene == .checkout else { return }
        fullName.value = "Halil Özel"
        email.value = "halil@example.com"
        street.value = "500 Market Street, Apt 4B"
        city.value = "San Francisco"
        postalCode.value = "94105"
        cardName.value = "Halil Özel"
        cardNumber.value = "4242424242424241"
        expiry.value = "1228"
        securityCode.value = "12"
        promoCode.value = "save10"
        await promoCode.waitForPendingCheck()
        await form.submit {
            try await pay()
        }
    }
}

struct CheckoutScreen: View {
    let scene: ScreenshotScene?
    @State private var model: CheckoutModel
    @State private var isPrepared = false
    @FocusState private var focus: FieldID?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    init(scene: ScreenshotScene?) {
        self.scene = scene
        let latency: Duration = scene == nil ? .milliseconds(600) : .milliseconds(300)
        _model = State(initialValue: CheckoutModel(service: CheckoutService(latency: latency)))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if horizontalSizeClass == .regular {
                        HStack(alignment: .top, spacing: 20) {
                            VStack(spacing: 20) {
                                contactCard
                                shippingCard
                            }
                            VStack(spacing: 20) {
                                paymentCard
                                summaryCard
                            }
                        }
                        .frame(maxWidth: 1100)
                    } else {
                        VStack(spacing: 16) {
                            contactCard
                            shippingCard
                            paymentCard
                            summaryCard
                        }
                    }
                }
                .padding(horizontalSizeClass == .regular ? 24 : 16)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .scrollDismissesKeyboard(.interactively)
            .formNavigationBar("Checkout")
            .formKeyboardToolbar($focus, form: model.form)
            .task {
                guard let scene, !isPrepared else { return }
                await model.prepare(for: scene)
                isPrepared = true
            }
            .signalsScreenshotReady(scene, when: isPrepared)
        }
    }

    // MARK: Cards

    private var contactCard: some View {
        FormCard(title: "Contact", systemImage: "person.crop.circle") {
            ValidatedTextField("Full name", field: model.fullName, prompt: "Jane Appleseed", kind: .name, focus: $focus)
            ValidatedTextField(
                "Email",
                field: model.email,
                prompt: "you@example.com",
                hint: "We'll send the receipt here.",
                kind: .email,
                focus: $focus
            )
        }
    }

    private var shippingCard: some View {
        FormCard(title: "Shipping address", systemImage: "shippingbox") {
            ValidatedTextField("Street address", field: model.street, prompt: "1 Infinite Loop", kind: .streetAddress, focus: $focus)
            HStack(alignment: .top, spacing: 12) {
                ValidatedTextField("City", field: model.city, prompt: "Cupertino", kind: .city, focus: $focus)
                ValidatedTextField("Postal code", field: model.postalCode, prompt: "95014", kind: .postalCode, focus: $focus)
                    .frame(maxWidth: 150)
            }
            CountryPicker(field: model.country)
        }
    }

    private var paymentCard: some View {
        FormCard(title: "Payment", systemImage: "creditcard") {
            ValidatedTextField("Name on card", field: model.cardName, prompt: "Jane Appleseed", kind: .name, focus: $focus)
            ValidatedTextField(
                "Card number",
                field: model.cardNumber,
                prompt: "1234 5678 9012 3456",
                kind: .creditCardNumber,
                focus: $focus
            )
            HStack(alignment: .top, spacing: 12) {
                ValidatedTextField("Expiry", field: model.expiry, prompt: "MM/YY", kind: .cardExpiry, focus: $focus)
                ValidatedTextField("Security code", field: model.securityCode, prompt: "CVC", kind: .cardSecurityCode, focus: $focus)
            }
            ValidatedTextField(
                "Promo code",
                field: model.promoCode,
                prompt: "Optional",
                hint: "Try SAVE10.",
                kind: .text,
                focus: $focus
            )
        }
    }

    private var summaryCard: some View {
        FormCard(title: "Order summary", systemImage: "bag") {
            ForEach(model.items) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 40, height: 40)
                        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.subheadline.weight(.medium))
                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(item.price.dollars)
                        .font(.subheadline)
                        .monospacedDigit()
                }
            }
            Divider()
            summaryRow("Subtotal", model.subtotal.dollars)
            summaryRow("Shipping", "Free")
            if model.discountPercent > 0 {
                summaryRow("Promo (\(model.discountPercent)% off)", "−" + model.discount.dollars, color: .green)
            }
            Divider()
            HStack {
                Text("Total")
                    .font(.headline)
                Spacer()
                Text(model.total.dollars)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }
            SubmitButton(
                "Pay \(model.total.dollars)",
                form: model.form,
                submittingTitle: "Processing payment…",
                successTitle: "Paid",
                successMessage: "Thank you! Your order is on its way.",
                action: { try await model.pay() },
                onInvalid: { firstInvalid in focus = firstInvalid }
            )
            .padding(.top, 4)
        }
    }

    private func summaryRow(_ title: String, _ value: String, color: Color = .primary) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .font(.subheadline)
    }
}

/// The country menu, a field that is always valid here but shows how pickers join a form.
struct CountryPicker: View {
    @Bindable var field: FormField<String>

    var body: some View {
        ValidatedField(field) {
            LabeledContent("Country") {
                Picker("Country", selection: $field.value) {
                    ForEach(CheckoutModel.countries, id: \.self) { country in
                        Text(country).tag(country)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .font(.subheadline)
        }
    }
}
