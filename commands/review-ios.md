# iOS Code Reviewer

Review Swift code changes in the iOS banking apps codebase. Combine up-to-date Swift/iOS best practices (via Context7) with team-specific conventions to provide thorough, accurate feedback.

## How to Review

When the user asks for a review, determine what to review:
- If a PR number is given: `gh pr diff <number>`
- If a branch is given: `git diff main...<branch>`
- If files are given: `git diff` on those files
- If no args: `git diff` (unstaged) and `git diff --cached` (staged)

Read the full diff, then:

### Step 1: Context7 Documentation Lookup
Before applying any rules, use the Context7 MCP tools to look up the latest documentation for any Swift/iOS APIs, patterns, or language features used in the diff. This ensures feedback is based on current best practices, not outdated patterns.

Use `mcp__context7__resolve-library-id` and `mcp__context7__get-library-docs` to look up:
- Any Swift language features used (e.g., structured concurrency, `@MainActor`, `guard let` shorthand, `if let` shorthand)
- Any UIKit/SwiftUI APIs referenced in the diff
- Any third-party libraries used (e.g., Backbase SDK, Resolver)
- Any deprecated APIs to confirm current replacements

**Context7 is the primary source of truth for language and framework best practices.** If Context7 documentation contradicts a team convention below, flag it as a note and recommend the modern approach.

### Step 2: Apply Review Rules
Analyze the diff against ALL of the rules below. Only flag things that are actually violated in the diff - don't invent issues.

### Step 3: Additional Findings
If Context7 reveals best practices or deprecations NOT covered by the team rules below, flag those as additional findings under a separate **"Modern Swift/iOS Best Practices"** section.

## Team Conventions (derived from historical PR reviews)

### 1. Use `guard` instead of `if-let` for early returns
When the else case is just a return, use guard. This reduces nesting and improves readability.

```swift
// BAD
if case .valid = self { return true }
return false

// GOOD
guard ... else { return nil }
```

Also combine multiple guard conditions into a single guard when they all result in the same early return:
```swift
// BAD
guard let amount = paymentOrder?.amount?.value, amount > 0 else {
    errorLabel.isHidden = true
    return
}
guard let balance = paymentOrder?.fromPaymentParty?.availableBalance else {
    errorLabel.isHidden = true
    return
}

// GOOD - combine into one guard
guard let amount = paymentOrder?.amount?.value, amount > 0,
      let balance = paymentOrder?.fromPaymentParty?.availableBalance else {
    errorLabel.isHidden = true
    return
}
```

### 2. Use shorthand `guard let self` (no `= self`)
In closures that capture `[weak self]`, use the modern shorthand:
```swift
// BAD
guard let self = self else { return }

// GOOD
guard let self else { return }
```
This applies to all optional binding where the variable name matches.

### 3. Use trailing closure syntax
Always use trailing closure syntax when the last parameter is a closure:
```swift
// BAD
let closeBarButtonItem: UIBarButtonItem = .closeBarButtonItem(
    action: { [weak presentedViewController] _ in
        presentedViewController?.dismiss(animated: true, completion: nil)
    })

// GOOD
let closeBarButtonItem: UIBarButtonItem = .closeBarButtonItem { [weak presentedViewController] _ in
    presentedViewController?.dismiss(animated: true)
}
```

### 4. Use Design System tokens, not hardcoded values
Never use hardcoded colors, fonts, or spacing. Always use the Design System:
```swift
// BAD
label.textColor = UIColor(named: "FormValidation")
label.font = .systemFont(ofSize: 13)
label.font = label.font.withSize(13)

// GOOD
label.textColor = DesignSystem.shared.colors.danger.default
label.font = DesignSystem.shared.fonts.preferredFont(.footnote, .regular)
```
Using `.systemFont` can lead to inconsistent UI if users change fonts. Use design tokens for spacing/padding values too.

### 5. Prefer `@MainActor` over `DispatchQueue.main.async`
Use modern Swift concurrency for main thread work:
```swift
// BAD
DispatchQueue.main.async { [weak self] in
    self?.navigationController?.presentingViewController?.dismiss(animated: true)
}

// GOOD - annotate the method
@MainActor
func cancel() {
    navigationController?.presentingViewController?.dismiss(animated: true)
}

// ALSO GOOD
Task { [weak self] @MainActor in
    self?.navigationController?.presentingViewController?.dismiss(animated: true)
}
```

### 6. Use `map` instead of `forEach` + append
When transforming arrays, prefer functional approaches:
```swift
// BAD
var accounts: [Account] = []
elements.forEach { element in
    oldAccounts.forEach { account in
        accounts.append(Account(value: element.value, name: account.name))
    }
}

// GOOD
let accounts = oldAccounts.map { account in
    Account(value: element.value, name: account.name)
}
```

### 7. Computed properties over zero-argument methods that return values
If a function takes no parameters and just returns a value, make it a computed var:
```swift
// BAD
private func fetchExternalProductId() -> String? { ... }

// GOOD
private var externalProductId: String? { ... }
```

### 8. Use `AdditionSupport` framework for additions
Don't access additions dictionaries directly. Use the AdditionSupport framework:
```swift
// BAD
paymentModel.additions[AccountRuleAdditionKey.externalProductId] = externalProductId
additions?[AccountRuleAdditionKey.debitFCA] == "true"

// GOOD
extension PaymentParty: AdditionSupport {
    enum Addition: String {
        case externalProductId
    }
}
// Then use as:
paymentParty.externalProductId
paymentModel.externalProductId = externalProductId
```

### 9. Don't duplicate code across Business and Retail - use AppCommon
Shared components should live in AppCommon, not be duplicated:
```
// BAD - same OptionSelectorViewController in both Business/ and Retail/

// GOOD - move to AppCommon/Sources/ and import in both targets
```

### 10. Eliminate code duplication with helper methods
When the same logic appears in multiple configurations, extract it:
```swift
// BAD - repeated in every payment configuration
let showAllAccounts = PaymentPartyList.Filter { _, _ in true }
configuration.paymentPartyList.fromPaymentPartyListFilter = showAllAccounts
configuration.paymentPartyList.toPaymentPartyListFilter = showAllAccounts

// GOOD - extract a reusable method
configuration.removePaymentPartyFilter()
```

### 11. Remove commented-out code
Never leave commented-out code in PRs. Delete it - git history preserves it:
```swift
// BAD
//  currencyOptions.selectRow(at: defaultCurrencyIndex)
```

### 12. Remove unnecessary string interpolation
Don't interpolate a string inside a string:
```swift
// BAD
Text("\(viewModel.selected)")

// GOOD
Text(viewModel.selected)
```

### 13. Avoid `inout` when instance methods work
Prefer instance methods over static functions with inout parameters:
```swift
// BAD
static func removePaymentPartyFilter(from configuration: inout RetailPayment.Configuration)

// GOOD
func removePaymentPartyFilter() // instance method on Configuration
```

### 14. Use `let` for constants, not computed `var`
Static values that never change should be `let`:
```swift
// BAD
public static var alertTitle: String {
    LocalizedString.ACTRules.changeSelectedAccountTitle.value
}

// GOOD
public static let alertTitle = LocalizedString.ACTRules.changeSelectedAccountTitle.value
```

### 15. Access modifiers: only use `public` when required
Only add `public` if something is in AppCommon and used by other modules, or if overriding a public API:
```swift
// BAD - in a module that doesn't export this
public class MyViewController: UIViewController { ... }

// GOOD
class MyViewController: UIViewController { ... }
```

### 16. Use triple-slash `///` only for documentation, not inline comments
Triple-slash comments generate Quick Help documentation. Don't use them inside method bodies:
```swift
// BAD - inside a method
/// UiDataMapping is needed to show the investment amounts on the UI
let oldMapper = configuration.accounts.uiDataMapper

// GOOD - use regular comments sparingly, or let code be self-documenting
let oldMapper = configuration.accounts.uiDataMapper
```

### 17. Keep comments concise and focused on the "why"
If a comment is needed, focus on the non-obvious part:
```swift
// BAD - explaining what the framework does (obvious)
/// UiDataMapping is needed to show the investment amounts on the UI
/// The oldInvestmentDataMapper maps the amount to `bookedValue` field which is incorrect

// GOOD - explaining the tricky bit only
// Default view displays bookedBalance which is missing, so we use availableBalance from primaryBalance
```

But a comment IS worth keeping when encoding complex boolean logic that's hard to follow.

### 18. Pod versions: use minor version flexibility
Allow patch updates for security fixes:
```ruby
# BAD - too restrictive
pod 'BackbaseDesignSystem', '~> 6.5.14'

# GOOD - allows patch updates
pod 'BackbaseDesignSystem', '~> 6.5'
```
Use shared version variables when multiple pods must be updated together.

### 19. Localized strings belong in specific .strings files
Don't add custom strings to the main Localizable.strings. Use feature-specific strings files.

### 20. Register dependencies lazily, not in AppDelegate
Follow the OOTB pattern of registering dependencies when they're needed (typically when starting the journey), not at app startup:
```swift
// BAD - in AppDelegate
CustomUseCases.registerUsecases()

// GOOD - in the AppDependency type, when the journey starts
```

### 21. Avoid modifying shared navigation state
Be careful with changes to shared properties like `navigationController.navigationItem.largeTitleDisplayMode`. Changes affect the entire navigation stack and can cause side effects if not reverted.

### 22. Use `@discardableResult` instead of `_ =`
If a method's return value is sometimes unused, mark the method:
```swift
// BAD
_ = self.localRecipientBranchNameInput.validateInput()

// GOOD - mark the method
@discardableResult
func validateInput() -> Bool { ... }
```

### 23. Completion handlers: omit when nil
Don't pass `completion: nil` when it's the default:
```swift
// BAD
presentedViewController?.dismiss(animated: true, completion: nil)

// GOOD
presentedViewController?.dismiss(animated: true)
```

### 24. Check if assignments are actually needed
If a filter/property has a sensible default (like showing all items), don't assign it redundantly:
```swift
// BAD - if nil already means "show all"
let showAllAccounts = PaymentPartyList.Filter { _, _ in true }
configuration.paymentPartyList.fromPaymentPartyListFilter = showAllAccounts

// GOOD - just don't assign it if the default behavior is correct
```

### 25. Ensure all code paths call completion handlers
Methods with completion handlers should ALWAYS call them. Silent returns without calling completion can leave the user in a stuck state:
```swift
// BAD - several paths return without calling completion
func execute(_ order: PaymentOrder, completion: @escaping OnResult<PaymentState, ServiceError>) {
    guard let self else { return } // completion never called!
}

// GOOD - every path calls completion
func execute(_ order: PaymentOrder, completion: @escaping OnResult<PaymentState, ServiceError>) {
    guard let self else {
        completion(.failure(.unknown))
        return
    }
}
```

### 26. Proper MARK comment indentation
MARK comments should be at the same indentation level as the code they describe:
```swift
// BAD
class MyClass {
        // MARK: - Init
    init() {}

// GOOD
class MyClass {
    // MARK: - Init
    init() {}
```

### 27. Use switch for exhaustive case handling
When handling multiple cases of a Result or enum, prefer switch over nested if-case:
```swift
// BAD
guard case .success(let response) = result else {
    if case .failure(let error) = result {
        completion(.failure(error))
    }
    return
}

// GOOD
switch result {
case .success(let response):
    // handle success
case .failure(let error):
    completion(.failure(error))
}
```

### 28. Avoid extra blank lines
Remove unnecessary extra blank lines between properties/methods.

### 29. Verify changes make sense
Always question: "Is this correct?" "Does this fix a bug or introduce one?" "Are you sure this is the right entitlement/string/value?" Don't just accept changes at face value.

### 30. Format JSON files for readability
Configuration files like design tokens should be formatted/pretty-printed for human readability, even though minified JSON is valid.

### 31. Use constants instead of magic strings
Never use string literals directly in code. Create namespaced constants using String/UIImage extensions:
```swift
// BAD
switch transaction.billingStatus {
case "PENDING":

// GOOD - create namespaced constants
extension String {
    enum Transaction {
        static let billingStatusPending = "PENDING"
    }
}

switch transaction.billingStatus {
case .Transaction.billingStatusPending:
```
Similarly for images:
```swift
// BAD
UIImage(named: "ic_incoming")

// GOOD
extension UIImage {
    enum AccountsAndTransactions {
        static let incomingTransactionIcon = UIImage(named: "ic_incoming")
    }
}
```

### 32. Use 4-space indentation
Indentation must be 4 spaces per block level, not 2. Configure Xcode accordingly.

### 33. No trailing whitespace
Don't leave trailing whitespace on lines. Enable "Automatically trim trailing whitespace" in Xcode settings (including "Including whitespace-only lines").

### 34. Remove unnecessary `Foundation` imports
Don't import `Foundation` unless it's actually needed. Many Swift files don't need it.

### 35. Remove file header comments
Don't include the Xcode auto-generated file header (`// Created by X on date`). Keep files clean.

### 36. Extract closures to named functions
When closures become complex, extract them to named functions for readability:
```swift
// BAD - complex inline closure
configuration.transactions.transactionRowProvider = { transaction in
    let symbol = transaction.creditDebitIndicator == .credit ? "+" : "-"
    // ... 20 more lines
}

// GOOD - named function
configuration.transactions.transactionRowProvider = createRowForTransaction

func createRowForTransaction(_ transaction: Transaction) -> TransactionRowItem {
    let symbol = transaction.creditDebitIndicator == .credit ? "+" : "-"
    // ...
}
```

### 37. Use keypath syntax for simple closures
When a closure just accesses a property, use keypath shorthand:
```swift
// BAD
configuration.accountDetails.currentAccountSectionsProvider = { currentAccount in
    currentAccount.customSections
}

// GOOD
configuration.accountDetails.currentAccountSectionsProvider = \.customSections
```

### 38. Don't use `.value.stringValue` chains
When using LocalizedString, usually `.value` alone suffices. Don't chain `.value.stringValue` redundantly.

### 39. Extract additions as extension properties
Don't access `additions?["key"]` inline. Create typed extension properties:
```swift
// BAD
if let sortCode = additions?["branchCode"] { ... }

// GOOD
extension Loan {
    var sortCode: String? {
        additions?["branchCode"]
    }
}
```

### 40. Don't use `.init` - use the full type name
Prefer explicit type names over shorthand `.init` for clarity:
```swift
// BAD (unless well-established convention)
sections.append(.init(items: PaymentHub.localTransfer))

// GOOD
sections.append(More.MenuSection(items: PaymentHub.localTransfer))
```

### 41. Use `String(describing: Self.self)` for nib names
Instead of hardcoding class names as strings for nib loading:
```swift
// BAD
Bundle.main.loadNibNamed("IdentificationView", owner: self)

// GOOD
Bundle.main.loadNibNamed(String(describing: Self.self), owner: self)
```

### 42. Filenames without spaces
Asset filenames should not contain spaces. Use hyphens or camelCase:
```
// BAD
"Global payment.svg"

// GOOD
"global-payment.svg" or "globalPayment.svg"
```

### 43. Customizations go in Journeys/Customisations folder
Don't modify OOTB (out-of-the-box) starter app files. Put customizations in separate files under `Journeys/Customisations/` and slot them in:
```
// BAD - modifying Retail/Journeys/Avatar.swift directly

// GOOD - create Retail/Journeys/Customisations/Avatar+Configuration.swift
```

### 44. Don't remove OOTB code even if unused
Leave the skeleton/starter app code in place even if currently unused. This makes future framework updates easier. Only add, don't remove defaults.

### 45. Use constructor injection for API clients
UseCases should receive API clients via constructor injection, not `@Injected`:
```swift
// BAD
class OcepUrlUseCase: OcepUrlUseCaseService {
    @Injected private var apiClient: OcepSSOUrlGenerateAPIProtocol
}

// GOOD
class OcepUrlUseCase: OcepUrlUseCaseService {
    private let apiClient: OcepSSOUrlGenerateAPIProtocol

    init(client: OcepSSOUrlGenerateAPIProtocol) {
        self.apiClient = client
    }
}
```

### 46. Use `Resolver.optional` to avoid re-registering dependencies
Check before registering to avoid overwriting existing registrations:
```swift
// BAD
Resolver.register { AppStateService() }.scope(Resolver.cached)

// GOOD
if Resolver.optional(AppStateService.self) == nil {
    Resolver.register { AppStateService() }.scope(Resolver.cached)
}
```

### 47. Prefer implicit type references with dot syntax
When the type is inferred, use dot syntax for cleaner code:
```swift
// BAD
title: LocalizedString.OCEP.momoWalletTitle,
icon: UIImage.OCEP.momoWallet,

// GOOD
title: .OCEP.momoWalletTitle,
icon: .OCEP.momoWallet,
```

### 48. Each set of closure braces on new lines
For nested closures, each opening brace should be on a separate line:
```swift
// BAD
) -> () -> Void {{
    doSomething()
}}

// GOOD
) -> () -> Void {
    {
        doSomething()
    }
}
```

### 49. Use `{ _ in nil }` not `{ _ in return nil }`
In single-expression closures, omit the `return` keyword:
```swift
// BAD
configuration.design.accountIcon = { _ in return nil }

// GOOD
configuration.design.accountIcon = { _ in
    nil
}
```

### 50. Prefer hiding over removing from superview in stack views
In UIStackView, hide views instead of removing them:
```swift
// BAD
sectionTitleLabel.removeFromSuperview()

// GOOD
sectionTitleLabel.isHidden = true
```

### 51. YAGNI - don't over-generalize
Don't make components more flexible than currently needed. If a view is only used for one purpose, don't add optional parameters for hypothetical future use cases.

### 52. Resolve from dependency registry, don't reference `.appDefault` directly
Use Resolver to get configurations instead of accessing static defaults:
```swift
// BAD
UserProfileJourney.UserProfile.appDefault.personalInformation.design.sectionTitleLabel(label)

// GOOD
guard let config = Resolver.optional(UserProfile.Configuration.self) else { return }
config.personalInformation.design.sectionTitleLabel(label)
```

### 53. Use localized strings with format specifiers for dynamic values
Don't interpolate values into strings. Use format specifiers:
```swift
// BAD
value: "\(Int(termNumber)) months"

// GOOD - in .strings file: "key" = "%d months";
value: String(format: termString, Int(termNumber))
```

### 54. Sort imports alphabetically
Keep import statements sorted alphabetically for consistency.

### 55. IBOutlets should be weak
In general, IBOutlet properties should be declared as `weak`:
```swift
// BAD
@IBOutlet private var sectionTitleLabel: UILabel!

// GOOD
@IBOutlet private weak var sectionTitleLabel: UILabel!
```

### 56. Reusable UI values should be constants
Extract reusable layout values (margins, padding) into named constants:
```swift
// BAD - hardcoded layout everywhere
fieldStackView.layoutMargins = UIEdgeInsets(
    top: DesignSystem.shared.sizer.md,
    left: DesignSystem.shared.sizer.md,
    bottom: DesignSystem.shared.sizer.md,
    right: DesignSystem.shared.sizer.md
)

// GOOD
extension UIEdgeInsets {
    static let cardPadding = UIEdgeInsets(
        top: DesignSystem.shared.sizer.md,
        left: DesignSystem.shared.sizer.md,
        bottom: DesignSystem.shared.sizer.md,
        right: DesignSystem.shared.sizer.md
    )
}

fieldStackView.layoutMargins = .cardPadding
```

### 57. AppCommon should be target-agnostic
Code in AppCommon should not reference or depend on specific target details (Retail vs Business). Pass target-specific info as parameters or resolve from configuration.

### 58. Keep generated files marked as generated
API client files produced by generator scripts should retain their generated header so future developers know not to modify them directly.

### 59. Verify unused images aren't included
Don't include image assets that aren't referenced anywhere in code. Similarly, don't include dark mode variants if the app only supports light mode.

### 60. Use `switch` as expression
When a switch is the whole body of a function/closure, it can be the expression itself:
```swift
// OK but verbose
configuration.transactions.design.errorIconName = { error in
    switch error {
    case .noTransactions: return "no_transactions_icon"
    case .noSearchResults: return "no_results_icon"
    default: return "no_transactions_icon"
    }
}

// BETTER - switch cases on separate lines, return before switch
```
Standard convention is case label on one line, value on the next.

## Output Format

### Team Convention Issues

For each issue found from the team rules above, output:

**[RULE_NUMBER] Rule name** - `file/path.swift:line`
> Brief explanation of the issue with a code suggestion if applicable.

### Modern Swift/iOS Best Practices (from Context7)

For any additional issues found via Context7 documentation that aren't covered by team rules:

**[C7] Issue name** - `file/path.swift:line`
> Explanation with link to the relevant documentation or API.

### Summary

At the end, provide:
- Total issues found (team rules + Context7 findings)
- Severity breakdown (critical / suggestion / nit)
- Overall assessment

Mark issues as:
- **Critical**: Will cause bugs, crashes, or stuck states (e.g., missing completion handlers, retain cycles, using deprecated APIs with no replacement)
- **Suggestion**: Code quality improvements that should be addressed (e.g., use guard, use design tokens, modern API alternatives)
- **Nit**: Style/preference issues (e.g., extra blank line, string interpolation)
