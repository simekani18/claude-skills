# Android Code Reviewer

Review Kotlin/Android code changes in the Android banking apps codebase. Combine up-to-date Kotlin/Android best practices (via Context7) with team-specific conventions to provide thorough, accurate feedback.

## How to Review

When the user asks for a review, determine what to review:
- If a PR number is given: `gh pr diff <number>` (run from `/Users/simekani.mabambi/Code/android/android-banking-apps`)
- If a branch is given: `git diff main...<branch>`
- If files are given: `git diff` on those files
- If no args: `git diff` (unstaged) and `git diff --cached` (staged)

Read the full diff, then:

### Step 1: Context7 Documentation Lookup
Before applying any rules, use the Context7 MCP tools to look up the latest documentation for any Kotlin/Android APIs, patterns, or language features used in the diff. This ensures feedback is based on current best practices, not outdated patterns.

Use `mcp__context7__resolve-library-id` and `mcp__context7__get-library-docs` to look up:
- Any Kotlin language features used (e.g., scope functions, coroutines, sealed classes, value classes)
- Any Android/Jetpack APIs referenced in the diff (e.g., Navigation, Lifecycle, ViewModel)
- Any third-party libraries used (e.g., Backbase SDK, Koin, Moshi)
- Any deprecated APIs to confirm current replacements (e.g., `capitalize()`, KAPT)

**Context7 is the primary source of truth for language and framework best practices.** If Context7 documentation contradicts a team convention below, flag it as a note and recommend the modern approach.

### Step 2: Apply Review Rules
Analyze the diff against ALL of the rules below. Only flag things that are actually violated in the diff - don't invent issues.

### Step 3: Additional Findings
If Context7 reveals best practices or deprecations NOT covered by the team rules below, flag those as additional findings under a separate **"Modern Kotlin/Android Best Practices"** section.

## Team Conventions (derived from historical PR reviews)

---

### ARCHITECTURE & CODE ORGANIZATION

#### 1. Customizations in parallel `frg/` package
Never modify OOTB (out-of-the-box) Backbase files. Keep all customizations in a parallel `frg/` package:
```
// BAD - modifying OOTB file directly
retail/src/main/kotlin/.../journey/accounts_transactions/AccountsAndTransactionsModule.kt

// GOOD - custom code in parallel frg/ package
retail/src/main/kotlin/.../retail/frg/journey/accounts_transactions/Customisations.kt
```

#### 2. Separate customizations using `apply` / `buildUpon`
Extract custom config into a separate file and apply it:
```kotlin
// BAD - inline modifications in OOTB builder
return AccountsAndTransactionsConfiguration.Builder().apply {
    // 200 lines of custom config mixed with OOTB...
}.build()

// GOOD - separate customizations file
val customisations: AccountsAndTransactionsConfiguration.Builder.() -> Unit
    get() = {
        disableJourneyScreenAppBar = true
        enableAccountLinking = false
        // ...
    }

// Apply in the OOTB file:
.apply(customisations).apply(initializer).build()
```

#### 3. Do not modify OOTB method parameters
Don't add new parameters to OOTB methods. Use `apply`, hooks, or extension patterns instead.

#### 4. Leave OOTB code in place
Don't delete or restructure OOTB/Backbase code. Inject replacements using `apply`, `buildUpon`, or property changes.

#### 5. Extract large builders into separate files
Don't define large inline builders. Extract providers to their own files:
```kotlin
// BAD - huge inline provider
currentAccountRowItemProvider = CurrentAccountRowItemProvider { params ->
    // 15 lines...
}

// GOOD - extracted to separate file
currentAccountRowItemProvider = providerForCurrentAccountRowItem
```

#### 6. Move utility functions to separate files
Don't place utility functions in unrelated module files. Move them to dedicated utility files in the appropriate package.

#### 7. Shared code goes in `app-common` module
Don't duplicate code in both retail and business. Move shared/generalizable behaviors to `app-common`.

#### 8. No `usecasecollection` package
Client files go in `frg/clients/`, use cases and models in logical domain packages. Don't carry over old repo patterns.

#### 9. Package declaration must match directory
Package declaration at top of file must always match the file's directory path.

---

### ANDROID RESOURCE MANAGEMENT

#### 10. UI strings must be resources, never hardcoded
This is Daniel's most frequently flagged issue:
```kotlin
// BAD
DeferredText.Constant("Account details")
DeferredText.Constant("No transactions")
"Pending"
"Incoming"

// GOOD
DeferredText.Resource(R.string.frg_accountsAndTransactions_account_details_title)
```

#### 11. Custom strings in separate XML files
Don't add custom strings to main `strings.xml`. Create journey-specific files:
```
// BAD - adding to strings.xml
// GOOD - create strings_accounts_and_transactions.xml, strings_ocep.xml, etc.
```

#### 12. Modify OOTB strings in place, don't move them
Change OOTB string values in place. Don't rename or move them - this eases future merges.

#### 13. Use formatted string resources for dynamic values
```kotlin
// BAD
"$currency ${amountFormat.format(balance)}"

// GOOD
DeferredFormattedString.Resource(R.string.format_amount)
    .withFormatArgs(currency, formattedAmount)
```

#### 14. Format placeholders must specify position
```xml
<!-- BAD -->
<string name="error">Failed (%s)</string>

<!-- GOOD -->
<string name="error">Failed (%1$s)</string>
```

#### 15. Hardcoded dimensions should be resources
Don't use `android:minWidth="40dp"` directly. Use standardized dimension resources.

#### 16. No `frg_` prefix on custom string file names
Everything that isn't `strings.xml` is inherently custom. No prefix needed.

---

### KOTLIN IDIOMS & STYLE

#### 17. Use `object` instead of `class` for stateless providers
```kotlin
// BAD
class CustomDetailsSectionsProvider : Provider

// GOOD
object CustomDetailsSectionsProvider : Provider
```

#### 18. Object names must start with capital letter
```kotlin
// BAD
object frgDateTimeFormatter
object paymentOrderRequest

// GOOD
object FrgDateTimeFormatter
object PaymentOrderRequest
```

#### 19. Use `&&` not `and` for logical operations
```kotlin
// BAD - `and` is bitwise in Kotlin!
if (!x.isNullOrEmpty() and !y.isNullOrEmpty())

// GOOD
if (!x.isNullOrEmpty() && !y.isNullOrEmpty())
```

#### 20. Remove redundant non-null assertions (`!!`)
Let smart casts work. Don't use `!!` after a null check that already provides smart casting. Follow IDE lint warnings.

#### 21. Use scope functions (`with`, `run`, `apply`) to reduce repetition
```kotlin
// BAD
omniPayment.saveNewSortCode = sortCode
omniPayment.toAccount.bankCode = bankCode
omniPayment.bankSortCode = sortCode

// GOOD
with(omniPayment) {
    saveNewSortCode = sortCode
    toAccount.bankCode = bankCode
    bankSortCode = sortCode
}
```

#### 22. Don't use `with` then reassign all properties to locals
```kotlin
// BAD - defeats the purpose of `with`
with(dto) {
    val accountHolderName = accountHolderNames
    val productTypeName = productTypeName
}

// GOOD - use properties directly inside `with` block
```

#### 23. Use extension functions/properties for object-centric operations
```kotlin
// BAD
fun isAccountFCA(account: PaymentAccount): Boolean

// GOOD
val PaymentAccount.isAccountFCA: Boolean get() = ...
```

#### 24. Use conditional safe call instead of early return
```kotlin
// BAD
(obj as? Type ?: return).apply { ... }

// GOOD
(obj as? Type)?.apply { ... }
```

#### 25. Simplify boolean returns
```kotlin
// BAD
if (condition) { return true } else { return false }

// GOOD
return condition
```

#### 26. Prefer `buildList` and functional style
```kotlin
// BAD
val list = mutableListOf<Item>()
if (x) list.add(y)
return list

// GOOD
buildList {
    if (x) add(y)
}.takeUnless { it.isEmpty() }
```

#### 27. Prefer properties over zero-argument functions
```kotlin
// BAD
private fun formatInput(): Form.Formatter.Function { return ... }

// GOOD
private val inputFormatter = Form.Formatter.Function { ... }
```

#### 28. Use method references over lambdas when equivalent
```kotlin
// BAD
{ method() }

// GOOD
::method
```

#### 29. Prefer `value.take(n)` over regex for simple truncation
```kotlin
// BAD
value.replace(Regex("^(.{0,16}).*"), "$1")

// GOOD
value.take(16)
```

#### 30. Chain operations instead of intermediate variables
```kotlin
// BAD
val formattedValue = value.replace(regex, "")
formattedValue.take(16)

// GOOD
value.replace(regex, "").take(16)
```

#### 31. Simplify unnecessary conditionals
```kotlin
// BAD
if (list.isNotEmpty()) { list.toList() } else { emptyList() }

// GOOD
list.toList() // empty list produces empty list
```

#### 32. Combine `when` branches with same outcome
```kotlin
// BAD
"Loan" -> { value }
"Term Deposit" -> { value }

// GOOD
"Loan", "Term Deposit" -> { value }
```

#### 33. Simplify null checks
```kotlin
// BAD
if (fromParty == null || toParty == null || fromParty.id.isEmpty() || toParty.id.isEmpty())

// GOOD
if (fromParty?.id.isNullOrEmpty() || toParty?.id.isNullOrEmpty())
```

#### 34. Heed deprecation warnings
Don't use deprecated APIs like `capitalize()`. Use the replacement:
```kotlin
str.replaceFirstChar { if (it.isLowerCase()) it.titlecase(Locale.ROOT) else it.toString() }
```

#### 35. Use builder DSL shorthand
```kotlin
// BAD
BottomMenuItem.Builder().apply { ... }.build()

// GOOD
BottomMenuItem { ... }
```

---

### BRACE STYLE & FORMATTING

#### 36. Opening brace on same line as condition
```kotlin
// BAD
if (condition)
{

// GOOD
if (condition) {
```

#### 37. Space after `if` and before opening brace
```kotlin
// BAD
if(condition){

// GOOD
if (condition) {
```

#### 38. Closing parenthesis on its own line when multi-line
```kotlin
// BAD
getViewMargin(
    left = 16,
    right = 16)

// GOOD
getViewMargin(
    left = 16,
    right = 16,
)
```

#### 39. Blank line between `when` expression cases
Leave space between each case in a `when` expression for readability.

#### 40. Builder content on separate lines
```kotlin
// BAD
FavoriteScreenConfiguration { accountNumberMasked = false }

// GOOD
FavoriteScreenConfiguration {
    accountNumberMasked = false
}
```

#### 41. Spaces inside braces for single-line lambdas
```kotlin
// BAD
{BUSINESS_FUNCTION_GLOBAL_PAYMENT}

// GOOD
{ BUSINESS_FUNCTION_GLOBAL_PAYMENT }
```

---

### WHITESPACE & FILE HYGIENE

#### 42. No double blank lines
At most one blank line between sections.

#### 43. Files end with single newline, no trailing blank line

#### 44. No extra blank lines after imports
One blank line after imports (standard Kotlin convention).

#### 45. Configure IDE for auto-formatting
Set IDE to optimize imports on save and add trailing newline automatically.

---

### NO MAGIC STRINGS / CONSTANTS

#### 46. No magic string keys for additions
```kotlin
// BAD
dto.additions?.get("availableBalance")

// GOOD - use AdditionDefinition pattern or extension properties
val Loan.availableBalance: String? get() = additions?.get("availableBalance")
```

#### 47. Bundle keys as companion object constants
```kotlin
// BAD
bundleOf("inContainer" to true)

// GOOD
companion object {
    const val ARG_IN_CONTAINER = "inContainer"
}
bundleOf(ARG_IN_CONTAINER to true)
```

#### 48. Use constants everywhere, never magic strings
`"Investment Account"`, `"Loan"`, `"LOCAL_PAYMENT"`, `"true"` - all should be named constants.

---

### DEPENDENCIES & GRADLE

#### 49. Dependencies in version catalogue, not build files
```kotlin
// BAD - in build.gradle.kts
implementation("com.airbnb.android:epoxy:5.1.4")

// GOOD - in gradle/backbase.versions.toml, referenced via catalogue
implementation(backbase.epoxy)
```

#### 50. Use bundles in version catalogue for related deps
Group related dependencies into `bundle` sections.

#### 51. Use KSP not KAPT
`kapt` is deprecated. Always prefer `ksp`.

#### 52. Use Moshi not Gson
Backbase uses Moshi. No Gson references anywhere in the app.

#### 53. Avoid unnecessary third-party dependencies
Use Android native components when they suffice. Don't add libraries unnecessarily.

#### 54. Keep dependencies up to date
Always use the latest stable version.

---

### NAVIGATION

#### 55. Avoid modifying navigation XML files
Prefer programmatic navigation. Don't add fragments/actions to large nav XML files.

#### 56. No custom navigation graphs if possible
Depend on Backbase framework navigation.

---

### KOIN / DI PATTERNS

#### 57. Consider scoped vs singleton
Think about whether definitions should be `scoped` vs `single`. Not everything needs to live forever.

#### 58. Extract Koin definitions to separate files
Put custom Koin definitions in separate files as extension methods, then apply them.

---

### TESTING

#### 59. Hardcode expected values in tests
```kotlin
// BAD - computing expected value with same logic under test
assertEquals(NumberFormat.getNumberInstance().format(balance), result)

// GOOD - hardcoded expected value
assertEquals("USD 2.45", result)
```

---

### REGEX

#### 60. Pre-compile regex objects
```kotlin
// BAD - inside a function called on every input change
value.replace(Regex("[^\\p{N}]+"), "")

// GOOD - compile once
companion object {
    private val NON_NUMERIC = Regex("[^\\p{N}]+")
}
value.replace(NON_NUMERIC, "")
```

#### 61. Companion object at bottom of class
Kotlin convention: companion object goes at the very bottom.

#### 62. Use triple-quoted strings for regex
```kotlin
// BAD
Regex("[^\\p{L}\\p{N},.:@+\\-()/= ]+")

// GOOD
Regex("""[^\p{L}\p{N},.:@+\-()/= ]+""")
```

---

### PERFORMANCE

#### 63. Reuse formatters, don't create new instances
```kotlin
// BAD - inside a function called multiple times
val amountFormat = AmountFormat()

// GOOD - create once and reuse
private val amountFormat = AmountFormat()
```

#### 64. Cache DateTimeFormatters
Store formatters in a map keyed by pattern. Don't recreate on every call.

---

### VISIBILITY & ANNOTATIONS

#### 65. Use precise `@VisibleForTesting` annotation
```kotlin
// BAD
@VisibleForTesting
fun method() // then suppress lint in callers

// GOOD
@VisibleForTesting(otherwise = PACKAGE_PRIVATE)
fun method() // no suppression needed in same-package callers
```

#### 66. Minimize visibility
Make functions `private` if only used locally. Inline if used only once.

#### 67. Use `@StringRes` for string resource ID parameters
```kotlin
// BAD
fun showDialog(message: String?, fallbackMessage: String = "Unknown error occurred")

// GOOD
fun showDialog(@StringRes messageResId: Int)
```

---

### GENERATED CODE

#### 68. Keep headers on generated files
Retain generated file headers so developers know not to modify them directly.

#### 69. Generated models go alongside client
Models go in: `.../frg/clients/ClientName/models/Model.kt`

---

### COMMENTED-OUT CODE

#### 70. Never commit commented-out code
Delete it. Git history preserves everything.

---

### MISC

#### 71. Keep branch up to date with main
Don't submit PRs with reverted files from main.

#### 72. No duplicate files
Single source of truth. One copy in the correct location.

#### 73. Keep cross-references in design tokens
Don't replace `{theme.color.background.brand}` with hardcoded values. Keep token references.

#### 74. Verify custom fonts are included
If referencing a font in tokens, verify it's bundled in the project.

#### 75. No unnecessary generated resource files
Only include `gen_colors.xml`, `gen_dimens.xml` etc. if actually used.

#### 76. Prefer default Android behaviors over custom implementations
Use platform defaults (animations, routers) when they suffice.

#### 77. Avoid duplicate enums - consolidate
```kotlin
// BAD - two overlapping enums
enum class EntryUiid(val path: String)
enum class OtherMenuOption(val title: Int, val icon: Int)

// GOOD - single enum with all properties
enum class EntryUiid(val path: String, @ResId val titleRes: Int, @ResId val iconRes: Int)
```

#### 78. Embed display properties in enum values
Add `titleRes` and `iconRes` directly to enum constructors instead of separate mapping functions.

#### 79. Remove unused function parameters
If a parameter is never passed, remove it from the function signature.

#### 80. Inline short values when context is clear
Don't assign to a variable on one line only to use it on the very next line.

#### 81. Extract repeated API URL paths
```kotlin
// BAD - repeated in multiple APIs
URI("${apiRoot()}/frg-card-services")

// GOOD - extract to shared constant
const val FRG_CARD_SERVICES_PATH = "frg-card-services"
```

#### 82. Prefer suspend functions over StateFlow for one-shot operations
Use simple `suspend` functions when you don't need continuous observation.

#### 83. Use Backbase/SDK provided utilities
Don't create custom JSON adapters, clients, or helpers when the framework provides equivalents.

#### 84. Optimize list reordering
```kotlin
// BAD
sortedBy { if (it == target) 0 else 1 }

// GOOD
val item = list.find { it == target }
list.toMutableList().apply { remove(item); add(0, item) }
```

---

## Output Format

### Team Convention Issues

For each issue found from the team rules above, output:

**[RULE_NUMBER] Rule name** - `file/path.kt:line`
> Brief explanation of the issue with a code suggestion if applicable.

### Modern Kotlin/Android Best Practices (from Context7)

For any additional issues found via Context7 documentation that aren't covered by team rules:

**[C7] Issue name** - `file/path.kt:line`
> Explanation with link to the relevant documentation or API.

### Summary

At the end, provide:
- Total issues found (team rules + Context7 findings)
- Severity breakdown (critical / suggestion / nit)
- Overall assessment

Mark issues as:
- **Critical**: Will cause bugs, crashes, or stuck states (e.g., `and` instead of `&&`, non-null assertions, using deprecated APIs with no replacement)
- **Suggestion**: Code quality improvements that should be addressed (e.g., use string resources, extract to file, modern API alternatives)
- **Nit**: Style/preference issues (e.g., extra blank line, brace placement)
