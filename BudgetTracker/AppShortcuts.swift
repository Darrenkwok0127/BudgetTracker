import AppIntents
import Foundation

enum ShortcutTransactionType: String, AppEnum {
    case expense
    case income
    
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Transaction Type"
    static var caseDisplayRepresentations: [ShortcutTransactionType: DisplayRepresentation] = [
        .expense: "Expense (支出)",
        .income: "Income (收入)"
    ]
}

// MARK: - 1. "Global Log" Shortcut (Manual with Confirmation)
struct GlobalLogIntent: AppIntent {
    static var title: LocalizedStringResource = "Global Log"
    static var description = IntentDescription("Record an expense or income manually and save it to your budget tracker.")
    
    @Parameter(title: "Type", default: .expense)
    var type: ShortcutTransactionType
    
    @Parameter(title: "Amount")
    var amount: Double
    
    @Parameter(title: "Category", default: "Food & Drink")
    var category: String
    
    @Parameter(title: "Account Name", default: "Wallet (Cash)")
    var accountName: String
    
    @Parameter(title: "Note", default: "")
    var note: String
    
    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$type) of \(\.$amount) for \(\.$category) using \(\.$accountName)") {
            \.$note
        }
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        // Ask user to confirm before saving
        try await requestConfirmation(
            dialog: "Confirm saving \(type.rawValue) of \(store.currency) \(String(format: "%.2f", amount)) under \(category) (\(accountName))?"
        )
        
        let matchedAccount = store.accounts.first(where: {
            $0.name.localizedCaseInsensitiveContains(accountName)
        }) ?? store.accounts.first
        
        guard let account = matchedAccount else {
            return .result(dialog: "No account found. Please open the app to create an account first.")
        }
        
        let txType: TransactionType = (type == .expense) ? .expense : .income
        let matchedCat = store.categories.first(where: {
            $0.nameEN.localizedCaseInsensitiveContains(category) || $0.nameZH.contains(category)
        })
        
        store.addTransaction(
            type: txType,
            amount: amount,
            categoryName: matchedCat?.localizedName(store.language) ?? category,
            categoryIcon: matchedCat?.icon ?? (txType == .expense ? "cart.fill" : "banknote.fill"),
            accountId: account.id,
            note: note.isEmpty ? "Logged via Global Log" : note
        )
        
        return .result(dialog: "Saved \(store.currency) \(String(format: "%.2f", amount)) to \(account.name)!")
    }
}

// MARK: - 2. Auto-Log Payment (For Apple Wallet Automations - No Confirmation Needed)
struct AutoLogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Auto Log Apple Wallet Payment"
    static var description = IntentDescription("Automatically logs a payment from Apple Wallet without opening the app.")
    
    @Parameter(title: "Amount")
    var amount: Double
    
    @Parameter(title: "Merchant / Note", default: "Apple Pay")
    var merchant: String
    
    @Parameter(title: "Account Name", default: "Credit Card")
    var accountName: String
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        let account = store.accounts.first(where: {
            $0.name.localizedCaseInsensitiveContains(accountName)
        }) ?? store.accounts.first
        
        if let account = account {
            store.addTransaction(
                type: .expense,
                amount: amount,
                categoryName: store.t("Shopping", "購物"),
                categoryIcon: "creditcard.fill",
                accountId: account.id,
                note: "Auto: \(merchant)"
            )
        }
        return .result(dialog: "Auto-logged \(amount) at \(merchant).")
    }
}

// MARK: - Register Shortcuts in iOS Shortcuts App
struct BudgetAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GlobalLogIntent(),
            phrases: [
                "Global log in \(.applicationName)",
                "Log expense in \(.applicationName)"
            ],
            shortTitle: "Global Log",
            systemImageName: "plus.circle.fill"
        )
    }
}
