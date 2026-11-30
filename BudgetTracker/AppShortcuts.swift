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

// MARK: - 1. iOS 27 Notification Trigger Action (Like 「記錄到Ching」)
struct LogPaymentNotificationIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Payment Notification"
    static var description = IntentDescription("Receives a payment notification from Wallet (Octopus), AlipayHK, HSBC, or PayMe and automatically records it in your budget app.")
    
    @Parameter(title: "Notification Body / Text")
    var notificationBody: String
    
    @Parameter(title: "Notification Title", default: "")
    var notificationTitle: String
    
    @Parameter(title: "App Name (Optional)", default: "")
    var appName: String
    
    static var parameterSummary: some ParameterSummary {
        Summary("Record payment from \(\.$notificationBody)") {
            \.$notificationTitle
            \.$appName
        }
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        let resultMessage = store.capturePaymentNotification(
            appName: appName,
            title: notificationTitle,
            body: notificationBody
        )
        return .result(dialog: "\(resultMessage)")
    }
}

// MARK: - 2. Apple Wallet Transaction Trigger Action (Octopus / Apple Pay)
struct AutoLogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Auto Log Apple Pay / Octopus"
    static var description = IntentDescription("Automatically records Apple Pay or Octopus transactions from the Shortcuts Transaction trigger.")
    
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
        
        let syntheticBody = "\(cardName) \(merchant) HK$\(store.formatExactDecimal(amount))"
        let resultMessage = store.capturePaymentNotification(
            appName: cardName,
            title: merchant,
            body: syntheticBody
        )
        return .result(dialog: "\(resultMessage)")
    }
}

// MARK: - 3. "Global Log" Shortcut (Manual with Confirmation)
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

// MARK: - Register App Shortcuts
struct BudgetAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogPaymentNotificationIntent(),
            phrases: [
                "Log payment notification in \(.applicationName)"
            ],
            shortTitle: "Log Payment Notification",
            systemImageName: "bell.badge.fill"
        )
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
