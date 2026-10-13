import Foundation
import Testing
@testable import FormKit

/// Records the values an asynchronous rule was asked to check.
actor CheckLog {
    private(set) var values: [String] = []

    func record(_ value: String) {
        values.append(value)
    }
}

struct Offline: Error {}

struct ServerDown: LocalizedError {
    var errorDescription: String? { "The server is down." }
}

@MainActor
@Suite("Asynchronous validation")
struct AsyncValidationTests {
    private func usernameField(
        log: CheckLog,
        debounce: Duration = .milliseconds(50),
        policy: ErrorDisplayPolicy = .onChange
    ) -> FormField<String> {
        FormField<String>(
            "username",
            initialValue: "",
            rules: [.required(), .minLength(3)],
            asyncRule: AsyncValidationRule(debounce: debounce, checkingMessage: "Checking availability…") { name in
                await log.record(name)
                return name == "taken" ? .invalid("That username is taken.") : .valid("@\(name) is available")
            },
            policy: policy
        )
    }

    @Test("typing quickly makes one check, for the last value")
    func debounce() async {
        let log = CheckLog()
        let field = usernameField(log: log)
        field.value = "hal"
        field.value = "hali"
        field.value = "halil"
        #expect(field.asyncState == .pending)
        #expect(field.isChecking)
        #expect(!field.isValid)

        await field.waitForPendingCheck()

        #expect(await log.values == ["halil"])
        #expect(field.asyncState == .valid("@halil is available"))
        #expect(field.isValid)
        #expect(field.isVisiblyValid)
        #expect(field.successMessage == "@halil is available")
    }

    @Test("no check runs while a synchronous rule fails")
    func syncRulesFirst() async {
        let log = CheckLog()
        let field = usernameField(log: log)
        field.value = "ha"
        #expect(field.asyncState == .idle)
        await field.waitForPendingCheck()
        #expect(await log.values.isEmpty)
        #expect(field.error == "Use at least 3 characters.")
    }

    @Test("an invalid answer shows right away, even under onBlur")
    func invalidAnswer() async {
        let log = CheckLog()
        let field = usernameField(log: log, debounce: .zero, policy: .onBlur)
        field.value = "taken"
        await field.waitForPendingCheck()
        #expect(field.asyncState == .invalid("That username is taken."))
        #expect(field.error == "That username is taken.")
        #expect(field.visibleError == "That username is taken.")
        #expect(!field.isValid)
    }

    @Test("onSubmit keeps even the asynchronous answer hidden")
    func onSubmitHidesAsyncAnswer() async {
        let log = CheckLog()
        let field = usernameField(log: log, debounce: .zero, policy: .onSubmit)
        field.value = "taken"
        await field.waitForPendingCheck()
        #expect(field.error == "That username is taken.")
        #expect(field.visibleError == nil)
        #expect(field.successMessage == nil)
    }

    @Test("a check that throws leaves the field failed")
    func thrownErrors() async {
        let offline = FormField<String>(
            "promo",
            initialValue: "",
            asyncRule: AsyncValidationRule(debounce: .zero, failureMessage: "Couldn't check the code right now.") { _ in
                throw Offline()
            },
            policy: .onChange
        )
        offline.value = "SAVE10"
        await offline.waitForPendingCheck()
        #expect(offline.asyncState == .failed("Couldn't check the code right now."))
        #expect(offline.visibleError == "Couldn't check the code right now.")
        #expect(!offline.isValid)

        let down = FormField<String>(
            "promo",
            initialValue: "",
            asyncRule: AsyncValidationRule(debounce: .zero) { _ in
                throw ServerDown()
            },
            policy: .onChange
        )
        down.value = "SAVE10"
        await down.waitForPendingCheck()
        #expect(down.asyncState == .failed("The server is down."))
    }

    @Test("validate skips the debounce and reuses the answer for the same value")
    func validateNow() async {
        let log = CheckLog()
        let field = usernameField(log: log, debounce: .seconds(60))
        field.value = "halil"
        #expect(field.asyncState == .pending)

        let valid = await field.validate()
        #expect(valid)
        #expect(field.asyncState == .valid("@halil is available"))

        let again = await field.validate()
        #expect(again)
        #expect(await log.values == ["halil"])
    }

    @Test("validate fails without checking when a synchronous rule fails")
    func validateSyncFailure() async {
        let log = CheckLog()
        let field = usernameField(log: log)
        let valid = await field.validate()
        #expect(!valid)
        #expect(await log.values.isEmpty)
    }

    @Test("an answer for an old value is ignored")
    func staleAnswer() async {
        let field = FormField<String>(
            "username",
            initialValue: "",
            asyncRule: AsyncValidationRule(debounce: .zero) { name in
                try await Task.sleep(for: .milliseconds(50))
                return .valid(name)
            }
        )
        field.value = "first"
        var spins = 0
        while field.asyncState != .checking && spins < 10_000 {
            await Task.yield()
            spins += 1
        }
        #expect(field.asyncState == .checking)

        field.value = "second"
        await field.waitForPendingCheck()
        #expect(field.asyncState == .valid("second"))
        #expect(field.value == "second")
    }

    @Test("reset cancels a pending check")
    func resetCancels() async {
        let log = CheckLog()
        let field = usernameField(log: log, debounce: .milliseconds(200))
        field.value = "halil"
        field.reset()
        #expect(field.asyncState == .idle)
        try? await Task.sleep(for: .milliseconds(300))
        #expect(await log.values.isEmpty)
        #expect(field.asyncState == .idle)
    }
}
