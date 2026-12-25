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

// MARK: - 1. Silent iOS 27 Notification Trigger (Title + Subtitle + Body + App)
struct LogPaymentNotificationIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Payment Notification"
    static var description = IntentDescription("Silently captures payment notifications using Title, Subtitle, Body, and App Name into your Main Menu Pending Area.")
    
    @Parameter(title: "Notification Title", default: "")
    var notificationTitle: String
    
    @Parameter(title: "Notification Subtitle", default: "")
    var notificationSubtitle: String
    
    @Parameter(title: "Notification Body", default: "")
    var notificationBody: String
    
    @Parameter(title: "App Name (Optional)", default: "")
    var appName: String
    
    static var parameterSummary: some ParameterSummary {
        Summary("Capture payment: \(\.$notificationTitle) | \(\.$notificationSubtitle) | \(\.$notificationBody)") {
            \.$appName
        }
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        let previousTopPending = store.pendingTransactions.first
        let previousTxIds = Set(store.transactions.map { $0.id })
        
        let resultMessage = store.capturePaymentNotification(
            appName: appName,
            title: notificationTitle,
            subtitle: notificationSubtitle,
            body: notificationBody,
            forcePending: true,
            sendSyncNotification: false
        )
        
        // Deliver auto-recorded notification if a rule auto-confirmed it, or rich pending notification if queued/merged
        if let newTx = store.transactions.first(where: { !previousTxIds.contains($0.id) }) {
            let byRule = resultMessage.contains("Auto-Confirmed by Rule") || resultMessage.contains("已依規則自動確認入帳")
            await store.deliverAutoRecordedNotification(for: newTx, autoConfirmedByRule: byRule)
        } else if let latestPending = store.pendingTransactions.first,
                  latestPending.id != previousTopPending?.id ||
                  latestPending.note != previousTopPending?.note ||
                  latestPending.accountId != previousTopPending?.accountId ||
                  latestPending.type != previousTopPending?.type {
            await store.deliverPendingNotification(for: latestPending)
        }
        
        return .result(dialog: "\(resultMessage)")
    }
}

// MARK: - 2. Silent Apple Wallet Transaction Trigger -> Main Menu Pending Area
struct AutoLogPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "Auto Log Apple Pay / Octopus"
    static var description = IntentDescription("Silently captures Apple Pay or Octopus transactions into your Main Menu Pending Area. Ignores taps with no amount.")
    
    // Optional String? stops Shortcuts from prompting you to type an amount
    // and directly accepts Wallet currency values like "HK$3.40" or "A$4.50"
    @Parameter(title: "Amount")
    var amount: String?
    
    @Parameter(title: "Merchant / Transit Name")
    var merchant: String?
    
    @Parameter(title: "Card / Account Name")
    var cardName: String?
    
    static var parameterSummary: some ParameterSummary {
        Summary("Auto log \(\.$amount) at \(\.$merchant) with \(\.$cardName)")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult {
        let store = BudgetStore.shared
        store.load()
        
        // Ignore detection if Wallet sent no amount (e.g., MTR entry / card read / $0)
        guard let rawAmount = amount?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawAmount.isEmpty,
              let parsedAmount = store.parseAmount(from: rawAmount),
              parsedAmount > 0 else {
            return .result()
        }
        
        let resolvedMerchant = (merchant?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? merchant!
            : "Octopus"
        let resolvedCard = (cardName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? cardName!
            : "Octopus"
        
        // Keep Wallet's currency symbol if present (e.g., HK$3.40 / A$5.00), otherwise use app default
        let amountWithCurrency = (rawAmount.contains("$") || rawAmount.contains(where: { $0.isASCII && $0.isLetter }))
            ? rawAmount
            : "\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(parsedAmount))"
        
        let syntheticBody = "\(resolvedCard) \(resolvedMerchant) \(amountWithCurrency)"
        
        store.capturePaymentNotification(
            appName: resolvedCard,
            title: resolvedMerchant,
            body: syntheticBody,
            forcePending: true
        )
        
        return .result()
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
