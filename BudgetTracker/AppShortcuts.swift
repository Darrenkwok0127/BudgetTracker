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
        
        try await requestConfirmation(
            dialog: "Confirm saving \(type.rawValue) of \(store.currency) \(store.formatExactDecimal(amount)) under \(category) (\(accountName))?"
        )
        
        guard let account = store.smartMatchAccount(sourceHint: accountName, text: note) else {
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
            note: note.isEmpty ? "Logged via Global Log" : note,
            categoryId: matchedCat?.id
        )
        
        return .result(dialog: "Saved \(account.currency) \(store.formatExactDecimal(amount)) to \(account.name)!")
    }
}

// MARK: - 2. Auto-Log Apple Pay & Octopus (Silent Background Logging)
struct AutoLogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Auto Log Apple Pay / Octopus"
    static var description = IntentDescription("Automatically records Apple Pay or Octopus card transactions (e.g., bus/MTR/retail) without opening the app.")
    
    @Parameter(title: "Amount")
    var amount: Double
    
    @Parameter(title: "Merchant / Transit Name", default: "Octopus")
    var merchant: String
    
    @Parameter(title: "Card / Account Name", default: "Octopus")
    var cardName: String
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        guard amount > 0,
              let account = store.smartMatchAccount(sourceHint: cardName, text: merchant) else {
            return .result(dialog: "Could not log payment.")
        }
        
        let matchedCat = store.smartMatchCategory(merchantOrText: "\(cardName) \(merchant)")
        
        store.addTransaction(
            type: .expense,
            amount: amount,
            categoryName: matchedCat?.localizedName(store.language) ?? store.t("Transport", "交通"),
            categoryIcon: matchedCat?.icon ?? "tram.fill",
            accountId: account.id,
            note: "Auto: \(merchant)",
            categoryId: matchedCat?.id
        )
        
        return .result(dialog: "Auto-logged \(account.currency) \(store.formatExactDecimal(amount)) at \(merchant) (\(account.name)).")
    }
}

// MARK: - 3. Auto-Log from Alert Text (HSBC, AlipayHK, PayMe SMS/Email Alerts)
struct AutoLogFromAlertTextIntent: AppIntent {
    static var title: LocalizedStringResource = "Auto Log from Payment Alert"
    static var description = IntentDescription("Parses an SMS, Email, or copied alert from HSBC, AlipayHK, PayMe, or Octopus and records the expense automatically.")
    
    @Parameter(title: "Alert Text")
    var alertText: String
    
    @Parameter(title: "Source App (e.g. HSBC, AlipayHK, PayMe)", default: "AlipayHK")
    var sourceApp: String
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        guard let amount = store.parseAmount(from: alertText) else {
            return .result(dialog: "No valid amount found in the alert text.")
        }
        
        guard let account = store.smartMatchAccount(sourceHint: sourceApp, text: alertText) else {
            return .result(dialog: "No matching account found.")
        }
        
        let matchedCat = store.smartMatchCategory(merchantOrText: "\(sourceApp) \(alertText)")
        
        store.addTransaction(
            type: .expense,
            amount: amount,
            categoryName: matchedCat?.localizedName(store.language) ?? store.t("Shopping", "購物"),
            categoryIcon: matchedCat?.icon ?? "qrcode",
            accountId: account.id,
            note: "Auto (\(sourceApp)): \(alertText.prefix(40))",
            categoryId: matchedCat?.id
        )
        
        return .result(dialog: "Auto-logged \(account.currency) \(store.formatExactDecimal(amount)) from \(sourceApp).")
    }
}

// MARK: - Register Shortcuts in Apple Shortcuts App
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
        AppShortcut(
            intent: AutoLogFromAlertTextIntent(),
            phrases: [
                "Auto log payment alert in \(.applicationName)"
            ],
            shortTitle: "Auto Log Alert",
            systemImageName: "bell.badge.fill"
        )
    }
}
