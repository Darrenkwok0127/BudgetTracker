import AppIntents
import Foundation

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

// MARK: - 2. Quick Action Shortcut (Expense, Transfer & Lock Screen Pending Interaction)
enum QuickActionMode: String, AppEnum {
    case expense
    case transfer
    case pending
    
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Action"
    static var caseDisplayRepresentations: [QuickActionMode: DisplayRepresentation] = [
        .expense: DisplayRepresentation(title: "Quick Expense (快速支出)", image: .init(systemName: "minus.circle.fill")),
        .transfer: DisplayRepresentation(title: "Transfer (帳戶轉帳)", image: .init(systemName: "arrow.left.arrow.right.circle.fill")),
        .pending: DisplayRepresentation(title: "Pending (待確認交易)", image: .init(systemName: "bell.badge.fill"))
    ]
}

struct QuickAccountEntity: AppEntity, Identifiable, Sendable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Account"
    static var defaultQuery = QuickAccountQuery()
    
    let id: UUID
    let name: String
    let currency: String
    let balanceText: String
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(currency) \(balanceText)"
        )
    }
}

struct QuickAccountQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [QuickAccountEntity] {
        let store = BudgetStore.shared
        store.load()
        let idSet = Set(identifiers)
        return store.accounts
            .filter { idSet.contains($0.id) }
            .map {
                QuickAccountEntity(
                    id: $0.id,
                    name: $0.name,
                    currency: $0.currency,
                    balanceText: store.formatExactDecimal($0.balance)
                )
            }
    }
    
    @MainActor
    func suggestedEntities() async throws -> [QuickAccountEntity] {
        let store = BudgetStore.shared
        store.load()
        return store.accounts.map {
            QuickAccountEntity(
                id: $0.id,
                name: $0.name,
                currency: $0.currency,
                balanceText: store.formatExactDecimal($0.balance)
            )
        }
    }
}

struct QuickCategoryEntity: AppEntity, Identifiable, Sendable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var defaultQuery = QuickCategoryQuery()
    
    let id: UUID
    let displayName: String
    let icon: String
    let typeRaw: String
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(displayName)",
            image: .init(systemName: icon)
        )
    }
}

struct QuickCategoryQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [QuickCategoryEntity] {
        let store = BudgetStore.shared
        store.load()
        let idSet = Set(identifiers)
        return store.categories
            .filter { idSet.contains($0.id) }
            .map {
                QuickCategoryEntity(
                    id: $0.id,
                    displayName: $0.localizedName(store.language),
                    icon: $0.icon,
                    typeRaw: $0.type.rawValue
                )
            }
    }
    
    @MainActor
    func suggestedEntities() async throws -> [QuickCategoryEntity] {
        let store = BudgetStore.shared
        store.load()
        return store.categories
            .filter { $0.type == .expense }
            .map {
                QuickCategoryEntity(
                    id: $0.id,
                    displayName: $0.localizedName(store.language),
                    icon: $0.icon,
                    typeRaw: $0.type.rawValue
                )
            }
    }
}

struct QuickActionIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Action"
    static var description = IntentDescription("Quickly record an expense, transfer money between accounts, or review and confirm/discard pending transactions directly from the lock screen.")
    static var openAppWhenRun: Bool = false
    
    @Parameter(title: "Action (Optional)")
    var action: QuickActionMode?
    
    @Parameter(title: "Amount (Optional)")
    var amount: Double?
    
    @Parameter(title: "Category (Optional)")
    var category: QuickCategoryEntity?
    
    @Parameter(title: "From / Payment Account (Optional)")
    var fromAccount: QuickAccountEntity?
    
    @Parameter(title: "To Account for Transfer (Optional)")
    var toAccount: QuickAccountEntity?
    
    @Parameter(title: "Note (Optional)")
    var note: String?
    
    static var parameterSummary: some ParameterSummary {
        Summary("Quick Action: \(\.$action)") {
            \.$amount
            \.$category
            \.$fromAccount
            \.$toAccount
            \.$note
        }
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BudgetStore.shared
        store.load()
        
        let selectedMode: QuickActionMode
        if let preset = action {
            selectedMode = preset
        } else {
            let pendingCount = store.pendingTransactions.count
            let expenseOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Quick Expense", "快速支出"))
            )
            let transferOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Transfer", "帳戶轉帳"))
            )
            let pendingOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Pending (\(pendingCount))", "待確認 (\(pendingCount))"))
            )
            
            let picked = try await requestChoice(
                between: [expenseOption, transferOption, pendingOption],
                dialog: IntentDialog(stringLiteral: store.t("What would you like to do?", "你想執行哪項操作？"))
            )
            if picked == transferOption {
                selectedMode = .transfer
            } else if picked == pendingOption {
                selectedMode = .pending
            } else {
                selectedMode = .expense
            }
        }
        
        let message: String
        switch selectedMode {
        case .expense:
            message = try await performQuickExpense(store: store)
        case .transfer:
            message = try await performTransfer(store: store)
        case .pending:
            message = try await performPendingInteraction(store: store)
        }
        return .result(dialog: "\(message)")
    }
    
    // MARK: - Helpers
    @MainActor
    private func pendingSummary(for record: TransactionRecord, using store: BudgetStore) -> String {
        let sign = (record.type == .income) ? "+" : (record.type == .transfer ? "⇄" : "-")
        let cur = store.accountCurrency(for: record.accountId)
        let amt = store.formatExactDecimal(record.amount)
        if record.type == .transfer {
            return "\(sign)\(cur) \(amt) • \(store.accountName(for: record.accountId)) → \(store.accountName(for: record.toAccountId))"
        }
        let sub = record.subcategoryName.map { " • \($0)" } ?? ""
        return "\(sign)\(cur) \(amt) • \(record.categoryName)\(sub) (\(store.accountName(for: record.accountId)))"
    }
    
    @MainActor
    private func pickSubcategory(for cat: CategoryItem, using store: BudgetStore) async throws -> String? {
        guard !cat.subcategories.isEmpty else { return nil }
        let noneOption = IntentChoiceOption(
            title: LocalizedStringResource(stringLiteral: store.t("None", "無（留空）"))
        )
        let subOptions = cat.subcategories.map { sub in
            IntentChoiceOption(title: LocalizedStringResource(stringLiteral: sub))
        }
        let picked = try await requestChoice(
            between: [noneOption] + subOptions,
            dialog: IntentDialog(stringLiteral: store.t("Choose a subcategory (optional)", "選擇子分類（選填）"))
        )
        if let idx = subOptions.firstIndex(of: picked) {
            return cat.subcategories[idx]
        }
        return nil
    }
    
    // MARK: - Quick Expense Flow
    @MainActor
    private func performQuickExpense(store: BudgetStore) async throws -> String {
        let expenseCategories = store.categories.filter { $0.type == .expense }
        guard !expenseCategories.isEmpty else {
            return store.t("No expense categories found. Open the app to add one.", "找不到支出分類，請開啟 App 新增。")
        }
        guard !store.accounts.isEmpty else {
            return store.t("No accounts found. Open the app to add one.", "找不到帳戶，請開啟 App 新增。")
        }
        
        let resolvedAmount: Double
        if let presetAmt = amount, presetAmt > 0 {
            resolvedAmount = store.cleanDecimal(presetAmt)
        } else {
            let typed = try await $amount.requestValue(
                IntentDialog(stringLiteral: store.t("How much did you spend?", "今次支出金額是多少？"))
            )
            let cleaned = store.cleanDecimal(typed)
            guard cleaned > 0 else {
                return store.t("Amount must be greater than 0.", "金額必須大於 0。")
            }
            resolvedAmount = cleaned
        }
        
        let chosenCatItem: CategoryItem
        if let presetCat = category,
           let found = expenseCategories.first(where: { $0.id == presetCat.id }) {
            chosenCatItem = found
        } else {
            let catEntities = expenseCategories.map {
                QuickCategoryEntity(
                    id: $0.id,
                    displayName: $0.localizedName(store.language),
                    icon: $0.icon,
                    typeRaw: $0.type.rawValue
                )
            }
            let pickedCat = try await $category.requestDisambiguation(
                among: catEntities,
                dialog: IntentDialog(stringLiteral: store.t("Choose a category", "選擇分類"))
            )
            guard let found = expenseCategories.first(where: { $0.id == pickedCat.id }) else {
                return store.t("Category not found.", "找不到所選分類。")
            }
            chosenCatItem = found
        }
        
        let chosenSubcategory = try await pickSubcategory(for: chosenCatItem, using: store)
        
        let chosenAcc: AccountItem
        if let presetAcc = fromAccount,
           let found = store.accounts.first(where: { $0.id == presetAcc.id }) {
            chosenAcc = found
        } else {
            let preferredId = chosenCatItem.preferredAccountId(forSubcategory: chosenSubcategory)
            let orderedAccounts = store.accounts.sorted { lhs, rhs in
                if lhs.id == preferredId { return true }
                if rhs.id == preferredId { return false }
                return false
            }
            let accEntities = orderedAccounts.map {
                QuickAccountEntity(
                    id: $0.id,
                    name: $0.name,
                    currency: $0.currency,
                    balanceText: store.formatExactDecimal($0.balance)
                )
            }
            let pickedAcc = try await $fromAccount.requestDisambiguation(
                among: accEntities,
                dialog: IntentDialog(stringLiteral: store.t("Choose payment account", "選擇付款帳戶"))
            )
            guard let found = store.accounts.first(where: { $0.id == pickedAcc.id }) else {
                return store.t("Account not found.", "找不到所選帳戶。")
            }
            chosenAcc = found
        }
        
        let cleanNote = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let catName = chosenCatItem.localizedName(store.language)
        
        store.addTransaction(
            type: .expense,
            amount: resolvedAmount,
            categoryName: catName,
            subcategoryName: chosenSubcategory,
            categoryIcon: chosenCatItem.icon,
            accountId: chosenAcc.id,
            note: cleanNote,
            categoryId: chosenCatItem.id
        )
        
        let catWithSub = chosenSubcategory.map { "\(catName) • \($0)" } ?? catName
        return store.t(
            "Saved -\(chosenAcc.currency) \(store.formatExactDecimal(resolvedAmount)) • \(catWithSub) (\(chosenAcc.name))",
            "已儲存 -\(chosenAcc.currency) \(store.formatExactDecimal(resolvedAmount)) • \(catWithSub) (\(chosenAcc.name))"
        )
    }
    
    // MARK: - Transfer Flow
    @MainActor
    private func performTransfer(store: BudgetStore) async throws -> String {
        guard store.accounts.count >= 2 else {
            return store.t("You need at least 2 accounts to make a transfer.", "轉帳需要至少 2 個帳戶。")
        }
        
        let allAccEntities = store.accounts.map {
            QuickAccountEntity(
                id: $0.id,
                name: $0.name,
                currency: $0.currency,
                balanceText: store.formatExactDecimal($0.balance)
            )
        }
        
        let sourceAcc: AccountItem
        if let presetFrom = fromAccount,
           let found = store.accounts.first(where: { $0.id == presetFrom.id }) {
            sourceAcc = found
        } else {
            let pickedFrom = try await $fromAccount.requestDisambiguation(
                among: allAccEntities,
                dialog: IntentDialog(stringLiteral: store.t("Transfer FROM which account?", "從哪個帳戶轉出？"))
            )
            guard let found = store.accounts.first(where: { $0.id == pickedFrom.id }) else {
                return store.t("Source account not found.", "找不到轉出帳戶。")
            }
            sourceAcc = found
        }
        
        let destEntities = allAccEntities.filter { $0.id != sourceAcc.id }
        let destAcc: AccountItem
        if let presetTo = toAccount,
           presetTo.id != sourceAcc.id,
           let found = store.accounts.first(where: { $0.id == presetTo.id }) {
            destAcc = found
        } else {
            let pickedTo = try await $toAccount.requestDisambiguation(
                among: destEntities,
                dialog: IntentDialog(stringLiteral: store.t("Transfer TO which account?", "轉入哪個帳戶？"))
            )
            guard let found = store.accounts.first(where: { $0.id == pickedTo.id }) else {
                return store.t("Destination account not found.", "找不到轉入帳戶。")
            }
            destAcc = found
        }
        
        let resolvedAmount: Double
        if let presetAmt = amount, presetAmt > 0 {
            resolvedAmount = store.cleanDecimal(presetAmt)
        } else {
            let typed = try await $amount.requestValue(
                IntentDialog(stringLiteral: store.t("Transfer amount (\(sourceAcc.currency))?", "轉帳金額（\(sourceAcc.currency)）？"))
            )
            let cleaned = store.cleanDecimal(typed)
            guard cleaned > 0 else {
                return store.t("Amount must be greater than 0.", "金額必須大於 0。")
            }
            resolvedAmount = cleaned
        }
        
        let cleanNote = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        store.addTransaction(
            type: .transfer,
            amount: resolvedAmount,
            categoryName: store.t("Transfer", "轉帳"),
            categoryIcon: "arrow.left.arrow.right",
            accountId: sourceAcc.id,
            toAccountId: destAcc.id,
            note: cleanNote
        )
        
        return store.t(
            "Transferred \(sourceAcc.currency) \(store.formatExactDecimal(resolvedAmount)): \(sourceAcc.name) → \(destAcc.name)",
            "已轉帳 \(sourceAcc.currency) \(store.formatExactDecimal(resolvedAmount))：\(sourceAcc.name) → \(destAcc.name)"
        )
    }
    
    // MARK: - Lock Screen Pending Interaction Flow
    @MainActor
    private func performPendingInteraction(store: BudgetStore) async throws -> String {
        guard !store.pendingTransactions.isEmpty else {
            return store.t("No pending transactions right now.", "目前沒有待確認交易。")
        }
        
        let targetItem: TransactionRecord
        if store.pendingTransactions.count == 1 {
            targetItem = store.pendingTransactions[0]
        } else {
            let count = store.pendingTransactions.count
            let pickOneOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Review One Item", "選擇單筆處理"))
            )
            let confirmAllOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Confirm All (\(count))", "全部確認 (\(count))"))
            )
            let clearAllOption = IntentChoiceOption(
                title: LocalizedStringResource(stringLiteral: store.t("Clear All (\(count))", "全部清除 (\(count))")),
                style: .destructive
            )
            
            let batchPick = try await requestChoice(
                between: [pickOneOption, confirmAllOption, clearAllOption],
                dialog: IntentDialog(stringLiteral: store.t("You have \(count) pending transactions.", "你有 \(count) 筆待確認交易。"))
            )
            
            if batchPick == confirmAllOption {
                let confirmedCount = store.confirmAllPendingTransactions()
                return store.t("Confirmed \(confirmedCount) pending transactions!", "已確認 \(confirmedCount) 筆待確認交易！")
            } else if batchPick == clearAllOption {
                try await requestConfirmation(
                    actionName: .custom(
                        acceptLabel: "\(store.t("Clear All", "全部清除"))",
                        acceptAlternatives: [],
                        denyLabel: "\(store.t("Cancel", "取消"))",
                        denyAlternatives: []
                    ),
                    dialog: IntentDialog(stringLiteral: store.t("Discard all \(count) pending transactions?", "確定清除全部 \(count) 筆待確認交易？"))
                )
                store.clearAllPendingTransactions(allowUndo: false)
                return store.t("Cleared all \(count) pending transactions.", "已清除全部 \(count) 筆待確認交易。")
            }
            
            let pendingSnapshot = store.pendingTransactions
            let pendingOptions = pendingSnapshot.map { item in
                IntentChoiceOption(title: LocalizedStringResource(stringLiteral: pendingSummary(for: item, using: store)))
            }
            let pickedOption = try await requestChoice(
                between: pendingOptions,
                dialog: IntentDialog(stringLiteral: store.t("Select a pending transaction", "選擇一筆待確認交易"))
            )
            guard let pickedIdx = pendingOptions.firstIndex(of: pickedOption) else {
                return store.t("Pending transaction is no longer available.", "該筆待確認交易已不存在。")
            }
            targetItem = pendingSnapshot[pickedIdx]
        }
        
        let summary = pendingSummary(for: targetItem, using: store)
        let confirmOpt = IntentChoiceOption(
            title: LocalizedStringResource(stringLiteral: store.t("Confirm & Save", "確認入帳"))
        )
        let changeAccountOpt = IntentChoiceOption(
            title: LocalizedStringResource(stringLiteral: store.t("Change Account & Confirm", "更換帳戶並確認"))
        )
        let changeCategoryOpt = IntentChoiceOption(
            title: LocalizedStringResource(stringLiteral: store.t("Change Category & Confirm", "更換分類並確認"))
        )
        let discardOpt = IntentChoiceOption(
            title: LocalizedStringResource(stringLiteral: store.t("Discard", "忽略並刪除")),
            style: .destructive
        )
        
        let options: [IntentChoiceOption] = (targetItem.type == .transfer)
            ? [confirmOpt, changeAccountOpt, discardOpt]
            : [confirmOpt, changeAccountOpt, changeCategoryOpt, discardOpt]
        
        let pickedAction = try await requestChoice(
            between: options,
            dialog: IntentDialog(stringLiteral: summary)
        )
        
        var updated = targetItem
        if pickedAction == discardOpt {
            store.dismissPendingTransaction(targetItem, allowUndo: false)
            return "\(store.t("Discarded: ", "已忽略："))\(summary)"
        } else if pickedAction == changeAccountOpt {
            let accEntities = store.accounts.map {
                QuickAccountEntity(
                    id: $0.id,
                    name: $0.name,
                    currency: $0.currency,
                    balanceText: store.formatExactDecimal($0.balance)
                )
            }
            let pickedAcc = try await $fromAccount.requestDisambiguation(
                among: accEntities,
                dialog: IntentDialog(stringLiteral: store.t("Select account", "選擇帳戶"))
            )
            updated.accountId = pickedAcc.id
            if updated.type == .transfer && updated.toAccountId == pickedAcc.id {
                updated.toAccountId = store.accounts.first(where: { $0.id != pickedAcc.id })?.id
            }
            store.confirmPendingTransaction(updated)
            return "\(store.t("Confirmed: ", "已確認："))\(pendingSummary(for: updated, using: store))"
        } else if pickedAction == changeCategoryOpt {
            let matchingCats = store.categories.filter { $0.type == updated.type }
            let catEntities = matchingCats.map {
                QuickCategoryEntity(
                    id: $0.id,
                    displayName: $0.localizedName(store.language),
                    icon: $0.icon,
                    typeRaw: $0.type.rawValue
                )
            }
            let pickedCat = try await $category.requestDisambiguation(
                among: catEntities,
                dialog: IntentDialog(stringLiteral: store.t("Select category", "選擇分類"))
            )
            if let catItem = matchingCats.first(where: { $0.id == pickedCat.id }) {
                updated.categoryName = catItem.localizedName(store.language)
                updated.categoryIcon = catItem.icon
                updated.subcategoryName = try await pickSubcategory(for: catItem, using: store)
            }
            store.confirmPendingTransaction(updated)
            return "\(store.t("Confirmed: ", "已確認："))\(pendingSummary(for: updated, using: store))"
        } else {
            store.confirmPendingTransaction(updated)
            return "\(store.t("Confirmed: ", "已確認："))\(summary)"
        }
    }
}

// MARK: - Register App Shortcuts (Only Log Payment Notification & Quick Action)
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
            intent: QuickActionIntent(),
            phrases: [
                "Quick action in \(.applicationName)",
                "Quick expense in \(.applicationName)",
                "Manage pending in \(.applicationName)"
            ],
            shortTitle: "Quick Action",
            systemImageName: "bolt.circle.fill"
        )
    }
}
