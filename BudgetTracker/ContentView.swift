import SwiftUI
import Combine
import UniformTypeIdentifiers
import AppIntents

struct ContentView: View {
    @StateObject private var store = BudgetStore.shared
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        TabView {
            MainMenuView()
                .tabItem {
                    Label(store.t("Add", "記帳"), systemImage: "square.grid.2x2.fill")
                }
            
            AccountsView()
                .tabItem {
                    Label(store.t("Account", "帳戶"), systemImage: "creditcard.fill")
                }
            
            TransactionsView()
                .tabItem {
                    Label(store.t("Transactions", "明細"), systemImage: "calendar")
                }
            
            SettingsView()
                .tabItem {
                    Label(store.t("Settings", "設定"), systemImage: "gearshape.fill")
                }
                .onAppear {
                    NotificationManager.shared.setup()
                }

        }
        .environmentObject(store)
        .preferredColorScheme(store.theme.colorScheme)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.load()
            }
        }
    }
}

// MARK: - Ledger Switcher Banner & Swipe Gesture
struct LedgerBanner: View {
    @EnvironmentObject var store: BudgetStore
    
    var body: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation { store.switchLedger(direction: -1) }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            
            Label(store.activeLedger?.name ?? "Personal", systemImage: store.activeLedger?.icon ?? "book.closed.fill")
                .font(.subheadline.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.accentColor.opacity(0.15))
                .foregroundStyle(Color.accentColor)
                .clipShape(Capsule())
            
            Button {
                withAnimation { store.switchLedger(direction: 1) }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

extension View {
    func ledgerSwipeGesture(store: BudgetStore) -> some View {
        self.simultaneousGesture(
            DragGesture(minimumDistance: 50)
                .onEnded { value in
                    if abs(value.translation.width) > abs(value.translation.height) * 1.5 {
                        withAnimation {
                            if value.translation.width < -50 {
                                store.switchLedger(direction: 1)
                            } else if value.translation.width > 50 {
                                store.switchLedger(direction: -1)
                            }
                        }
                    }
                }
        )
    }
}

// MARK: - TAB 1: Main Menu (Pending Area + Drag-to-Reorder Categories)
struct MainMenuView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var selectedCategoryForRecord: CategoryItem?
    @State private var selectedCategoryForEdit: CategoryItem?
    @State private var reviewingPending: TransactionRecord? = nil
    @State private var showAddCategory = false
    @State private var showTransferSheet = false
    @State private var draggedCategory: CategoryItem?
    @State private var showClearAllPendingAlert = false
    
    let columns = [GridItem(.adaptive(minimum: 80), spacing: 16)]
    
    var expenseCategories: [CategoryItem] {
        store.categories.filter { $0.type == .expense }
    }
    
    var incomeCategories: [CategoryItem] {
        store.categories.filter { $0.type == .income }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(store.t("Tap to record • Hold & drag to reorder • Swipe left/right to switch ledger", "點擊記帳 • 長按拖曳排序 • 左右滑動切換帳本"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                    
                    // Pending Transactions Area (Captured from Shortcuts)
                    if !store.pendingTransactions.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(
                                    "\(store.t("Pending Transactions", "待確認交易")) (\(store.pendingTransactions.count))",
                                    systemImage: "bell.badge.fill"
                                )
                                .font(.headline)
                                .foregroundStyle(.orange)
                                Spacer()
                                Text(store.t("Tap to edit & save", "點擊選擇帳戶與分類"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            
                            HStack(spacing: 8) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        _ = store.confirmAllPendingTransactions()
                                    }
                                } label: {
                                    Label(store.t("Confirm All", "全部確認"), systemImage: "checkmark.circle.fill")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.green.opacity(0.18))
                                        .foregroundStyle(.green)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                
                                Button(role: .destructive) {
                                    showClearAllPendingAlert = true
                                } label: {
                                    Label(store.t("Clear All", "全部清除"), systemImage: "trash.fill")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.red.opacity(0.14))
                                        .foregroundStyle(.red)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                
                                Spacer()
                            }
                            
                            ForEach(store.pendingTransactions) { pending in
                                HStack(spacing: 10) {
                                    Image(systemName: pending.type == .transfer ? "arrow.left.arrow.right.circle.fill" : pending.categoryIcon)
                                        .font(.title3)
                                        .foregroundStyle(pending.type == .income ? .green : (pending.type == .transfer ? .blue : .red))
                                        .frame(width: 30)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        let catLabel = pending.subcategoryName != nil
                                            ? "\(pending.categoryName) • \(pending.subcategoryName!)"
                                            : pending.categoryName
                                        Text("\(catLabel) • \(store.accountName(for: pending.accountId))")
                                            .font(.subheadline.bold())
                                            .foregroundStyle(Color.primary)
                                            .lineLimit(1)
                                        Text(pending.note)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    
                                    Spacer()
                                    
                                    Text("\(pending.type == .income ? "+" : (pending.type == .expense ? "-" : "⇄"))\(store.formatExactDecimal(pending.amount))")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(pending.type == .income ? .green : (pending.type == .transfer ? .blue : .red))
                                    
                                    Button {
                                        store.confirmPendingTransaction(pending)
                                    } label: {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.green)
                                    }
                                    .buttonStyle(.plain)
                                    
                                    Button {
                                        store.dismissPendingTransaction(pending)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.red.opacity(0.85))
                                    }
                                    .buttonStyle(.plain)

                                }
                                .padding(10)
                                .background(Color.appBackground)
                                .cornerRadius(12)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    reviewingPending = pending
                                }
                            }
                        }
                        .padding()
                        .background(Color.orange.opacity(0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                        )
                        .cornerRadius(16)
                    }
                    
                    // Expense Group
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.t("Expense", "支出"), systemImage: "arrow.down.circle.fill")
                            .font(.title3.bold())
                            .foregroundStyle(.red)
                        
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(expenseCategories) { item in
                                CategoryIconButton(item: item) {
                                    selectedCategoryForRecord = item
                                } onEdit: {
                                    selectedCategoryForEdit = item
                                }
                                .onDrag {
                                    draggedCategory = item
                                    return NSItemProvider(object: item.id.uuidString as NSString)
                                }
                                .onDrop(of: [.text], delegate: CategoryDropDelegate(
                                    targetItem: item,
                                    draggedItem: $draggedCategory,
                                    store: store
                                ))
                            }
                        }
                    }
                    .padding()
                    .background(Color.cardBackground)
                    .cornerRadius(16)
                    
                    // Income Group
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.t("Income", "收入"), systemImage: "arrow.up.circle.fill")
                            .font(.title3.bold())
                            .foregroundStyle(.green)
                        
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(incomeCategories) { item in
                                CategoryIconButton(item: item) {
                                    selectedCategoryForRecord = item
                                } onEdit: {
                                    selectedCategoryForEdit = item
                                }
                                .onDrag {
                                    draggedCategory = item
                                    return NSItemProvider(object: item.id.uuidString as NSString)
                                }
                                .onDrop(of: [.text], delegate: CategoryDropDelegate(
                                    targetItem: item,
                                    draggedItem: $draggedCategory,
                                    store: store
                                ))
                            }
                        }
                    }
                    .padding()
                    .background(Color.cardBackground)
                    .cornerRadius(16)
                }
                .padding()
            }
            .ledgerSwipeGesture(store: store)
            .navigationTitle(store.t("Quick Record", "快速記帳"))
            .onAppear { store.load() }
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .principal) {
                    LedgerBanner()
                }
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 12) {
                        Button { showTransferSheet = true } label: {
                            Image(systemName: "arrow.left.arrow.right")
                        }
                        .accessibilityLabel(store.t("Transfer", "轉帳"))
                        Button { showAddCategory = true } label: {
                            Image(systemName: "plus.circle")
                        }
                    }
                }
            }
            .undoToastHost(store: store)
            .fullScreenCover(item: $selectedCategoryForRecord) { category in
                AddTransactionSheet(categoryId: category.id)
            }
            .sheet(item: $selectedCategoryForEdit) { category in
                EditCategorySheet(category: category)
            }
            .sheet(item: $reviewingPending) { pending in
                ReviewPendingTransactionSheet(pending: pending)
            }
            .sheet(isPresented: $showAddCategory) {
                AddCategorySheet()
            }
            .sheet(isPresented: $showTransferSheet) {
                TransferSheet()
            }
            .alert(
                store.t("Clear all pending transactions?", "確定清除所有待確認交易？"),
                isPresented: $showClearAllPendingAlert
            ) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Clear All", "全部清除"), role: .destructive) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.clearAllPendingTransactions()
                    }
                }
            } message: {
                Text(store.t(
                    "This will discard all \(store.pendingTransactions.count) pending items without recording them.",
                    "這將會捨棄全部 \(store.pendingTransactions.count) 筆待確認紀錄，且不會入帳。"
                ))
            }
        }
    }
}

// MARK: - Review & Confirm Pending Transaction Sheet
struct ReviewPendingTransactionSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let pending: TransactionRecord
    
    @State private var type: TransactionType
    @State private var amountText: String
    @State private var accountId: UUID
    @State private var toAccountId: UUID?
    @State private var selectedCategoryName: String
    @State private var selectedCategoryIcon: String
    @State private var selectedSubcategory: String
    @State private var date: Date
    @State private var note: String
    @State private var seedShortcutRule: ShortcutRule? = nil
    
    init(pending: TransactionRecord) {
        self.pending = pending
        let store = BudgetStore.shared
        let matchedCat = store.categories.first(where: {
            $0.type == pending.type && ($0.nameEN == pending.categoryName || $0.nameZH == pending.categoryName)
        })
        _type = State(initialValue: pending.type)
        _amountText = State(initialValue: store.formatExactDecimal(pending.amount))
        _accountId = State(initialValue: pending.accountId)
        _toAccountId = State(initialValue: pending.toAccountId ?? store.accounts.first(where: { $0.id != pending.accountId })?.id)
        _selectedCategoryName = State(initialValue: matchedCat?.localizedName(store.language) ?? pending.categoryName)
        _selectedCategoryIcon = State(initialValue: matchedCat?.icon ?? pending.categoryIcon)
        _selectedSubcategory = State(initialValue: pending.subcategoryName ?? "")
        _date = State(initialValue: pending.date)
        _note = State(initialValue: pending.note)
    }
    
    var matchingCategories: [CategoryItem] {
        store.categories.filter { $0.type == type }
    }
    
    var activeCategory: CategoryItem? {
        matchingCategories.first(where: {
            $0.nameEN == selectedCategoryName || $0.nameZH == selectedCategoryName
        })
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Transaction Type & Amount", "交易類型與金額")) {
                    if let val = Double(amountText), val > 0,
                       let acc = store.accounts.first(where: { $0.id == accountId }) {
                        Section(store.t("Balance Preview", "餘額預覽")) {
                            if type == .income {
                                let newBal = acc.balance + val
                                Text("\(acc.name): \(store.formatExactDecimal(acc.balance)) → \(store.formatExactDecimal(newBal)) (+\(store.formatExactDecimal(val)))")
                                    .font(.caption.bold())
                                    .foregroundStyle(.green)
                            } else if type == .expense {
                                let newBal = acc.balance - val
                                Text("\(acc.name): \(store.formatExactDecimal(acc.balance)) → \(store.formatExactDecimal(newBal)) (-\(store.formatExactDecimal(val)))")
                                    .font(.caption.bold())
                                    .foregroundStyle(.red)
                            } else if let toId = toAccountId,
                                      let toAcc = store.accounts.first(where: { $0.id == toId }) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(acc.name): \(store.formatExactDecimal(acc.balance)) → \(store.formatExactDecimal(acc.balance - val)) (-\(store.formatExactDecimal(val)))")
                                        .font(.caption.bold())
                                        .foregroundStyle(.red)
                                    Text("\(toAcc.name): \(store.formatExactDecimal(toAcc.balance)) → \(store.formatExactDecimal(toAcc.balance + val)) (+\(store.formatExactDecimal(val)))")
                                        .font(.caption.bold())
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                    }
                    Picker(store.t("Type", "類型"), selection: $type) {
                        Text(store.t("Expense (-)", "支出 (-)")).tag(TransactionType.expense)
                        Text(store.t("Income (+)", "收入 (+)")).tag(TransactionType.income)
                        Text(store.t("Transfer (⇄)", "轉帳 (⇄)")).tag(TransactionType.transfer)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _, newType in
                        if let firstCat = store.categories.first(where: { $0.type == newType }) {
                            selectedCategoryName = firstCat.localizedName(store.language)
                            selectedCategoryIcon = firstCat.icon
                            selectedSubcategory = ""
                        } else if newType == .transfer {
                            selectedCategoryName = store.t("Transfer", "轉帳")
                            selectedCategoryIcon = "arrow.left.arrow.right"
                            selectedSubcategory = ""
                        }
                    }
                    
                    CalculatorAmountField(
                        text: $amountText,
                        placeholder: "0.00",
                        currencyLabel: store.accountCurrency(for: accountId),
                        showLeadingCurrency: true,
                        font: .title3.bold()
                    )
                }
                
                if type == .transfer {
                    Section(store.t("Select Accounts", "選擇轉帳帳戶")) {
                        Picker(store.t("From Account", "轉出帳戶"), selection: $accountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(acc.id)
                            }
                        }
                        Picker(store.t("To Account", "轉入帳戶"), selection: $toAccountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(Optional(acc.id))
                            }
                        }
                    }
                } else {
                    Section(store.t("Select Account & Category", "選擇帳戶與分類")) {
                        Picker(type == .income ? store.t("Receiving Account", "入帳帳戶") : store.t("Payment Account", "付款帳戶"), selection: $accountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(acc.id)
                            }
                        }
                        
                        Picker(store.t("Category", "分類"), selection: $selectedCategoryName) {
                            ForEach(matchingCategories) { cat in
                                Label(cat.localizedName(store.language), systemImage: cat.icon)
                                    .tag(cat.localizedName(store.language))
                            }
                        }
                        .onChange(of: selectedCategoryName) { _, newName in
                            if let cat = matchingCategories.first(where: { $0.localizedName(store.language) == newName }) {
                                selectedCategoryIcon = cat.icon
                                selectedSubcategory = ""
                            }
                        }
                        
                        if let subs = activeCategory?.subcategories, !subs.isEmpty {
                            Picker(store.t("Subcategory", "子分類"), selection: $selectedSubcategory) {
                                Text(store.t("None", "無")).tag("")
                                ForEach(subs, id: \.self) { sub in
                                    Text(sub).tag(sub)
                                }
                            }
                        }
                    }
                }
                
                Section(store.t("Date & Note", "日期與備註")) {
                    DatePicker(store.t("Date", "日期"), selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField(store.t("Note", "備註"), text: $note)
                }
                
                if type != .transfer {
                    Section {
                        Button {
                            seedShortcutRule = buildSeedRule()
                        } label: {
                            Label(store.t("Create Rule from This", "由此建立捷徑規則"), systemImage: "slider.horizontal.3")
                        }
                    } footer: {
                        Text(store.t(
                            "Pre-fills a new shortcut rule with this notification's keyword, price, category, and subcategory.",
                            "會自動帶入此通知的關鍵字、金額、分類與子分類來建立新規則。"
                        ))
                    }
                }
                
                Section {
                    Button(role: .destructive) {
                        store.dismissPendingTransaction(pending)
                        dismiss()
                    } label: {
                        Label(store.t("Discard Pending Record", "忽略並刪除此筆待確認"), systemImage: "trash")
                    }
                }
            }
            .sheet(item: $seedShortcutRule) { seed in
                AddEditShortcutRuleSheet(seedRule: seed)
            }
            .navigationTitle(store.t("Confirm Transaction", "確認待處理交易"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Insert", "確認入帳")) {
                        guard let val = Double(amountText), val > 0 else { return }
                        var confirmed = pending
                        confirmed.type = type
                        confirmed.amount = val
                        confirmed.accountId = accountId
                        confirmed.toAccountId = (type == .transfer) ? toAccountId : nil
                        confirmed.categoryName = (type == .transfer) ? store.t("Transfer", "轉帳") : selectedCategoryName
                        confirmed.categoryIcon = (type == .transfer) ? "arrow.left.arrow.right" : selectedCategoryIcon
                        confirmed.subcategoryName = selectedSubcategory.isEmpty ? nil : selectedSubcategory
                        confirmed.date = date
                        confirmed.note = note
                        store.confirmPendingTransaction(confirmed)
                        dismiss()
                    }
                    .disabled(Double(amountText) == nil || (Double(amountText) ?? 0) <= 0 || (type == .transfer && accountId == toAccountId))
                }
            }
        }
    }
    
    private func buildSeedRule() -> ShortcutRule {
        let suggestedKeywords = extractSuggestedKeywords(from: note)
        let parsedAmt = Double(amountText).map { store.cleanDecimal($0) } ?? store.cleanDecimal(pending.amount)
        let hasValidPrice = parsedAmt > 0
        let cleanSub = selectedSubcategory.trimmingCharacters(in: .whitespacesAndNewlines)
        let ruleTitle: String = {
            if let firstKW = suggestedKeywords.first, !cleanSub.isEmpty {
                return "\(firstKW) → \(cleanSub)"
            } else if !cleanSub.isEmpty {
                return cleanSub
            } else if let firstKW = suggestedKeywords.first {
                return firstKW
            }
            return ""
        }()
        return ShortcutRule(
            name: ruleTitle,
            isEnabled: true,
            keywords: suggestedKeywords,
            amountMatchMode: hasValidPrice ? .exactList : .any,
            matchAmounts: hasValidPrice ? [parsedAmt] : [],
            accountFilterId: nil,
            targetType: type,
            targetCategoryId: activeCategory?.id,
            targetCategoryName: activeCategory?.localizedName(store.language) ?? selectedCategoryName,
            targetSubcategory: cleanSub.isEmpty ? nil : cleanSub,
            targetAccountId: nil,
            autoConfirm: false
        )
    }
    
    private static let trailingCurrencyRegex = try! NSRegularExpression(
        pattern: #"\s*[：:\-]?\s*(?:HKD\$|HK\$|AUD\$|A\$|AU\$|US\$|HKD|AUD|USD|RMB|CNY|\$)\s*[0-9,]+(?:\.[0-9]+)?\s*$"#,
        options: [.caseInsensitive]
    )
    private static let trailingSeparatorRegex = try! NSRegularExpression(pattern: #"\s*[：:\-]\s*$"#, options: [])
    
    private func extractSuggestedKeywords(from rawNote: String) -> [String] {
        var cleaned = rawNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasPrefix("auto:") {
            cleaned = String(cleaned.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !cleaned.isEmpty else { return [] }
        
        let genericSenders: Set<String> = [
            "octopus", "八達通", "hsbc", "hsbc hk", "payme", "alipayhk", "alipay",
            "wallet", "銀包", "錢包", "apple pay", "bochk", "hang seng", "mox", "za bank"
        ]
        let accountNames = Set(store.accounts.map { $0.name.lowercased() })
        
        let parts = cleaned
            .replacingOccurrences(of: " | ", with: " • ")
            .components(separatedBy: " • ")
        
        var candidates: [String] = []
        var fallback: [String] = []
        for part in parts {
            // Strip trailing currency/price segments like "：HK$4.20" or " HK$94.3"
            var segment = part.trimmingCharacters(in: .whitespacesAndNewlines)
            let range1 = NSRange(segment.startIndex..<segment.endIndex, in: segment)
            segment = Self.trailingCurrencyRegex.stringByReplacingMatches(in: segment, range: range1, withTemplate: "")
            let range2 = NSRange(segment.startIndex..<segment.endIndex, in: segment)
            segment = Self.trailingSeparatorRegex.stringByReplacingMatches(in: segment, range: range2, withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            guard !segment.isEmpty else { continue }
            fallback.append(segment)
            let lower = segment.lowercased()
            if !genericSenders.contains(lower) && !accountNames.contains(lower) {
                if !candidates.contains(where: { $0.caseInsensitiveCompare(segment) == .orderedSame }) {
                    candidates.append(segment)
                }
            }
        }
        
        if !candidates.isEmpty {
            return candidates
        }
        return fallback.isEmpty ? [cleaned] : [fallback[0]]
    }
}

struct CategoryDropDelegate: DropDelegate {
    let targetItem: CategoryItem
    @Binding var draggedItem: CategoryItem?
    let store: BudgetStore
    
    func dropEntered(info: DropInfo) {
        guard let dragged = draggedItem,
              dragged.id != targetItem.id,
              dragged.type == targetItem.type else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            store.moveCategory(fromId: dragged.id, toId: targetItem.id)
        }
    }
    
    func performDrop(info: DropInfo) -> Bool {
        draggedItem = nil
        return true
    }
}

struct CategoryIconButton: View {
    @EnvironmentObject var store: BudgetStore
    let item: CategoryItem
    let onTap: () -> Void
    let onEdit: () -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: item.icon)
                .font(.title2)
                .frame(width: 52, height: 52)
                .background(item.displayColor.opacity(0.18))
                .foregroundStyle(item.displayColor)
                .clipShape(Circle())
            
            Text(item.localizedName(store.language))
                .font(.caption)
                .lineLimit(1)
                .foregroundStyle(Color.primary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .contextMenu {
            Button { onEdit() } label: {
                Label(store.t("Edit Category", "編輯分類"), systemImage: "pencil")
            }
        }
    }
}

// MARK: - RECORDING SCREEN (accentBlue + accentTeal + Compact Subcategories + Custom Numpad)
struct AddTransactionSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let categoryId: UUID
    
    @State private var expression = "0"
    @State private var selectedSubcategory: String? = nil
    @State private var selectedAccountId: UUID? = nil
    @State private var userManuallyPickedAccount = false
    @State private var note = ""
    @State private var date = Date()
    @State private var isContinuousInput = false
    @State private var repeatFrequency: RecurringFrequency? = nil
    @State private var savedToast = false
    
    @State private var showNoteAlert = false
    @State private var showAccountPicker = false
    @State private var showDatePicker = false
    @State private var showRepeatDialog = false
    @State private var showSubcategorySettings = false
    
    private let accentBlue = Color(red: 0, green: 0.47, blue: 0.83)
    private let accentTeal = Color(red: 0.25, green: 0.7, blue: 0.65)
    
    var category: CategoryItem? {
        store.categories.first(where: { $0.id == categoryId })
    }
    
    var activeCurrency: String {
        store.accountCurrency(for: selectedAccountId)
    }
    
    var activeSymbol: String {
        store.currencySymbol(for: activeCurrency)
    }
    
    var evalResult: CalculatorMath.EvalResult {
        CalculatorMath.evaluateDetailed(expression)
    }
    
    var evaluatedAmount: Double {
        if case .value(let val) = evalResult, val > 0 {
            return NSDecimalNumber(decimal: val).doubleValue
        }
        return 0
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Top Bar
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.title3.bold())
                        .foregroundStyle(.secondary)
                        .padding(8)
                }
                Spacer()
                if let cat = category {
                    HStack(spacing: 6) {
                        Image(systemName: cat.icon)
                            .foregroundStyle(cat.displayColor)
                        Text(cat.localizedName(store.language))
                            .font(.headline)
                    }
                }
                Spacer()
                Color.clear.frame(width: 36, height: 36)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            
            // Large Centered Amount Display
            Spacer()
            VStack(spacing: 8) {
                Text("\(activeSymbol)\(expression)")
                    .font(.system(size: 54, weight: .regular, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, 20)
                
                if case .divisionByZero = evalResult {
                    Text(store.t("Cannot divide by 0", "不能除以 0"))
                        .font(.caption.bold())
                        .foregroundStyle(.red)
                } else if CalculatorMath.hasOperator(expression), case .value(let val) = evalResult {
                    Text("= \(activeSymbol)\(CalculatorMath.format(val))")
                        .font(.subheadline.bold())
                        .foregroundStyle(val > 0 ? accentTeal : .orange)
                }
                
                if !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                if let freq = repeatFrequency {
                    Label(freq.localizedTitle(store.language), systemImage: "repeat")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(accentBlue.opacity(0.15))
                        .foregroundStyle(accentBlue)
                        .clipShape(Capsule())
                }
                
                if savedToast {
                    Text(store.t("✓ Saved! Ready for next record", "✓ 已儲存！請繼續輸入下一筆"))
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.green.opacity(0.2))
                        .foregroundStyle(.green)
                        .clipShape(Capsule())
                        .transition(.opacity)
                }
            }
            Spacer()
            
            // Compact Subcategory Pill Bar
            if let cat = category {
                ViewThatFits(in: .vertical) {
                    subcategoryPillsView(cat: cat)
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        subcategoryPillsView(cat: cat)
                    }
                    .frame(maxHeight: 84)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
            
            // Action Toolbar Strip (Note | Account | Date | Cont. Input)
            HStack(spacing: 0) {
                ToolbarActionButton(
                    icon: "note.text",
                    label: note.isEmpty ? store.t("Note", "備註") : store.t("Edited", "已填"),
                    isActive: !note.isEmpty
                ) { showNoteAlert = true }
                
                ToolbarActionButton(
                    icon: store.accountIcon(for: selectedAccountId),
                    label: store.accountName(for: selectedAccountId),
                    isActive: false
                ) { showAccountPicker = true }
                
                ToolbarActionButton(
                    icon: "calendar",
                    label: Calendar.current.isDateInToday(date)
                        ? store.t("Today", "今天")
                        : date.formatted(.dateTime.month(.abbreviated).day()),
                    isActive: !Calendar.current.isDateInToday(date)
                ) { showDatePicker = true }
                
                ToolbarActionButton(
                    icon: "repeat",
                    label: repeatFrequency?.localizedTitle(store.language) ?? store.t("Once", "單次"),
                    isActive: repeatFrequency != nil
                ) { showRepeatDialog = true }
                
                ToolbarActionButton(
                    icon: "infinity.circle",
                    label: store.t("Cont. Input", "連續記帳"),
                    isActive: isContinuousInput
                ) { isContinuousInput.toggle() }
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 4)
            .background(accentBlue)
            
            // Custom 5x4 Calculator Numpad (C, ÷, ×, =, ⌫, +, −)
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    actionKey(text: "C", tint: .orange, height: 42) { expression = "0" }
                    actionKey(text: "÷", tint: accentTeal, height: 42) { appendOperator("÷") }
                    actionKey(text: "×", tint: accentTeal, height: 42) { appendOperator("×") }
                    actionKey(text: "=", tint: .white, background: accentTeal, height: 42) { commitEquals() }
                }
                HStack(spacing: 6) {
                    numKey("7"); numKey("8"); numKey("9")
                    actionKey(systemImage: "delete.left", tint: accentTeal) { backspace() }
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in expression = "0" })
                }
                HStack(spacing: 6) {
                    numKey("4"); numKey("5"); numKey("6")
                    actionKey(text: "+", tint: accentTeal) { appendOperator("+") }
                }
                HStack(spacing: 6) {
                    numKey("1"); numKey("2"); numKey("3")
                    actionKey(text: "−", tint: accentTeal) { appendOperator("−") }
                }
                HStack(spacing: 6) {
                    Button { showAccountPicker = true } label: {
                        VStack(spacing: 2) {
                            Text(activeSymbol)
                                .font(.headline.bold())
                                .foregroundStyle(Color.primary)
                            Text(activeCurrency)
                                .font(.caption2.bold())
                                .foregroundStyle(accentTeal)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color.keyBackground)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    
                    numKey("0")
                    numKey(".")
                    
                    Button { saveRecord() } label: {
                        Image(systemName: "checkmark")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background((evaluatedAmount > 0 && selectedAccountId != nil) ? accentBlue : Color.gray.opacity(0.4))
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    .disabled(evaluatedAmount <= 0 || selectedAccountId == nil)
                }
            }
            .padding(8)
            .background(Color.appBackground)
        }
        .background(Color.appBackground)
        .onAppear {
            if let preferredId = category?.preferredAccountId(forSubcategory: selectedSubcategory),
               store.accounts.contains(where: { $0.id == preferredId }) {
                selectedAccountId = preferredId
            } else {
                selectedAccountId = store.accounts.first?.id
            }
        }
        .alert(store.t("Add Note", "新增備註"), isPresented: $showNoteAlert) {
            TextField(store.t("Enter note...", "輸入備註..."), text: $note)
            Button(store.t("Done", "完成"), role: .cancel) {}
        }
        .sheet(isPresented: $showAccountPicker) {
            NavigationStack {
                List(store.accounts) { acc in
                    Button {
                        selectedAccountId = acc.id
                        userManuallyPickedAccount = true
                        showAccountPicker = false
                    } label: {
                        HStack(spacing: 12) {
                            AccountIconView(icon: acc.icon, size: 28)
                            Text(acc.name).foregroundStyle(Color.primary)
                            Spacer()
                            Text("\(acc.currency) \(store.formatExactDecimal(acc.balance))")
                                .foregroundStyle(.secondary)
                            if selectedAccountId == acc.id {
                                Image(systemName: "checkmark").foregroundStyle(accentBlue)
                            }
                        }
                    }
                }
                .navigationTitle(store.t("Select Account", "選擇帳戶"))
                .iOSInlineTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(store.t("Close", "關閉")) { showAccountPicker = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                VStack {
                    DatePicker("", selection: $date, displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.graphical)
                        .padding()
                    Spacer()
                }
                .navigationTitle(store.t("Select Date", "選擇日期"))
                .iOSInlineTitle()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(store.t("Done", "完成")) { showDatePicker = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSubcategorySettings) {
            if let cat = category {
                SubcategorySettingsSheet(category: cat)
            }
        }
        .confirmationDialog(
            store.t("Repeat Schedule", "重複週期"),
            isPresented: $showRepeatDialog,
            titleVisibility: .visible
        ) {
            Button(store.t("Once (No Repeat)", "單次（不重複）")) {
                repeatFrequency = nil
            }
            ForEach(RecurringFrequency.allCases, id: \.self) { freq in
                Button(freq.localizedTitle(store.language)) {
                    repeatFrequency = freq
                }
            }
            Button(store.t("Cancel", "取消"), role: .cancel) {}
        }
    }
    
    @ViewBuilder
    private func subcategoryPillsView(cat: CategoryItem) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(cat.subcategories, id: \.self) { sub in
                Button {
                    let nextSub: String? = (selectedSubcategory == sub) ? nil : sub
                    selectedSubcategory = nextSub
                    if !userManuallyPickedAccount,
                       let preferredId = cat.preferredAccountId(forSubcategory: nextSub),
                       store.accounts.contains(where: { $0.id == preferredId }) {
                        selectedAccountId = preferredId
                    }
                } label: {
                    Text(sub)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selectedSubcategory == sub ? accentBlue : Color.pillBackground)
                        .foregroundStyle(selectedSubcategory == sub ? Color.white : Color.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            Button { showSubcategorySettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.caption)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.pillBackground)
                    .foregroundStyle(Color.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
    
    private func numKey(_ digit: String) -> some View {
        Button { appendDigit(digit) } label: {
            Text(digit)
                .font(.title2.bold())
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Color.keyBackground)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
    
    private func actionKey(
        text: String? = nil,
        systemImage: String? = nil,
        tint: Color,
        background: Color = Color.keyBackground,
        height: CGFloat = 54,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let text = text {
                    Text(text).font(.title2.bold())
                } else if let img = systemImage {
                    Image(systemName: img).font(.title3.bold())
                }
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(background)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
    
    private func appendDigit(_ d: String) {
        expression = CalculatorMath.appendDigit(d, to: expression)
    }
    
    private func appendOperator(_ op: String) {
        expression = CalculatorMath.appendOperator(op, to: expression)
    }
    
    private func backspace() {
        expression = CalculatorMath.backspace(expression)
    }
    
    private func commitEquals() {
        if case .value(let val) = evalResult {
            expression = CalculatorMath.format(val)
        }
    }
    
    private func saveRecord() {
        guard let cat = category,
              let accId = selectedAccountId,
              evaluatedAmount > 0 else { return }
        
        let ruleId = repeatFrequency != nil ? UUID() : nil
        let catName = cat.localizedName(store.language)
        
        store.addTransaction(
            type: cat.type,
            amount: evaluatedAmount,
            categoryName: catName,
            subcategoryName: selectedSubcategory,
            categoryIcon: cat.icon,
            accountId: accId,
            note: note,
            date: date,
            categoryId: cat.id,
            recurringPaymentId: ruleId
        )
        
        if let freq = repeatFrequency, let ruleId = ruleId {
            let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let rule = RecurringPayment(
                id: ruleId,
                title: trimmedNote.isEmpty ? catName : trimmedNote,
                type: cat.type,
                amount: evaluatedAmount,
                categoryName: catName,
                subcategoryName: selectedSubcategory,
                categoryIcon: cat.icon,
                accountId: accId,
                ledgerId: store.activeLedgerId,
                note: note,
                frequency: freq,
                startDate: date,
                nextDueDate: freq.nextDate(from: date, occurrenceIndex: 1),
                occurrenceIndex: 1,
                isActive: true,
                autoPost: true,
                lastProcessedDate: date
            )
            store.addRecurringPayment(rule)
        }
        
        if isContinuousInput {
            expression = "0"
            note = ""
            repeatFrequency = nil
            withAnimation { savedToast = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { savedToast = false }
            }
        } else {
            dismiss()
        }
    }
}

struct ToolbarActionButton: View {
    let icon: String
    let label: String
    let isActive: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                if icon.hasPrefix("emoji:") || icon.hasPrefix("brand:") {
                    AccountIconView(icon: icon, size: 20)
                } else {
                    Image(systemName: icon)
                        .font(.body.bold())
                        .foregroundStyle(.white)
                }
                Text(label)
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.95))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(isActive ? Color.white.opacity(0.25) : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Subcategory Settings Sheet
struct SubcategorySettingsSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let category: CategoryItem
    
    @State private var subcategories: [String]
    @State private var newSub = ""
    
    init(category: CategoryItem) {
        self.category = category
        _subcategories = State(initialValue: category.subcategories)
    }
    
    var body: some View {
        NavigationStack {
            List {
                Section(store.t("Add Subcategory", "新增子分類")) {
                    HStack {
                        TextField(store.t("Subcategory name...", "輸入子分類名稱..."), text: $newSub)
                        Button {
                            let trimmed = newSub.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty && !subcategories.contains(trimmed) {
                                subcategories.append(trimmed)
                                newSub = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title3)
                        }
                        .disabled(newSub.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                
                Section(store.t("Drag to Reorder • Swipe to Delete", "拖曳排序 • 滑動刪除")) {
                    ForEach(subcategories, id: \.self) { sub in
                        Text(sub)
                    }
                    .onMove { from, to in
                        subcategories.move(fromOffsets: from, toOffset: to)
                    }
                    .onDelete { offsets in
                        subcategories.remove(atOffsets: offsets)
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(store.t("Subcategories", "子分類設定"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        var updated = category
                        updated.subcategories = subcategories
                        store.updateCategory(updated)
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Wrapping Flow Layout
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}

// MARK: - Edit & Add Category Sheets
struct EditCategorySheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let originalCategory: CategoryItem
    
    @State private var nameEN: String
    @State private var nameZH: String
    @State private var selectedIcon: String
    @State private var selectedColorName: String
    @State private var subcategories: [String]
    @State private var newSubcategory = ""
    @State private var showDeleteConfirm = false
    
    let availableIcons = [
        "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill",
        "heart.fill", "doc.text.fill", "bag.fill", "cart.fill",
        "house.fill", "bolt.fill", "gamecontroller.fill", "airplane",
        "banknote.fill", "gift.fill", "briefcase.fill", "chart.line.uptrend.xyaxis",
        "book.fill", "music.note", "pawprint.fill", "star.fill"
    ]
    
    init(category: CategoryItem) {
        self.originalCategory = category
        _nameEN = State(initialValue: category.nameEN)
        _nameZH = State(initialValue: category.nameZH)
        _selectedIcon = State(initialValue: category.icon)
        _selectedColorName = State(initialValue: category.colorName)
        _subcategories = State(initialValue: category.subcategories)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Category Name", "分類名稱")) {
                    TextField(store.t("Name (English)", "名稱（英文）"), text: $nameEN)
                    TextField(store.t("Name (Traditional Chinese)", "名稱（繁體中文）"), text: $nameZH)
                }
                
                Section(store.t("Color", "顏色")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: 12) {
                        ForEach(CategoryColorOption.allCases, id: \.self) { option in
                            Circle()
                                .fill(option.color)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: selectedColorName == option.rawValue ? 3 : 0)
                                        .padding(-3)
                                )
                                .onTapGesture { selectedColorName = option.rawValue }
                        }
                    }
                    .padding(.vertical, 6)
                }
                
                Section(store.t("Icon", "圖示")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 12) {
                        ForEach(availableIcons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title3)
                                .frame(width: 42, height: 42)
                                .foregroundStyle(selectedIcon == icon ? CategoryColorOption.color(from: selectedColorName) : Color.primary)
                                .background(selectedIcon == icon ? CategoryColorOption.color(from: selectedColorName).opacity(0.2) : Color.clear)
                                .clipShape(Circle())
                                .onTapGesture { selectedIcon = icon }
                        }
                    }
                    .padding(.vertical, 6)
                }
                
                Section(store.t("Subcategories", "子分類")) {
                    HStack {
                        TextField(store.t("Add subcategory...", "新增子分類..."), text: $newSubcategory)
                        Button {
                            let trimmed = newSubcategory.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty && !subcategories.contains(trimmed) {
                                subcategories.append(trimmed)
                                newSubcategory = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title3)
                        }
                        .disabled(newSubcategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    ForEach(subcategories, id: \.self) { sub in
                        HStack {
                            Text(sub)
                            Spacer()
                            Button(role: .destructive) {
                                subcategories.removeAll { $0 == sub }
                            } label: {
                                Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                
                Section {
                    Button(role: .destructive) { showDeleteConfirm = true } label: {
                        Label(store.t("Delete Category", "刪除此分類"), systemImage: "trash")
                    }
                }
            }
            .navigationTitle(store.t("Edit Category", "編輯分類"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        var updated = originalCategory
                        updated.nameEN = nameEN.isEmpty ? nameZH : nameEN
                        updated.nameZH = nameZH.isEmpty ? nameEN : nameZH
                        updated.icon = selectedIcon
                        updated.colorName = selectedColorName
                        updated.subcategories = subcategories
                        store.updateCategory(updated)
                        dismiss()
                    }
                    .disabled(nameEN.isEmpty && nameZH.isEmpty)
                }
            }
            .alert(store.t("Delete this category?", "確定刪除此分類？"), isPresented: $showDeleteConfirm) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Delete", "刪除"), role: .destructive) {
                    store.deleteCategory(originalCategory)
                    dismiss()
                }
            }
        }
    }
}

struct AddCategorySheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    
    @State private var nameEN = ""
    @State private var nameZH = ""
    @State private var type: TransactionType = .expense
    @State private var selectedIcon = "star.fill"
    @State private var selectedColorName = "orange"
    
    let availableIcons = [
        "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill",
        "heart.fill", "doc.text.fill", "bag.fill", "cart.fill",
        "house.fill", "bolt.fill", "gamecontroller.fill", "airplane",
        "banknote.fill", "gift.fill", "briefcase.fill", "star.fill"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                Picker(store.t("Type", "類型"), selection: $type) {
                    Text(store.t("Expense", "支出")).tag(TransactionType.expense)
                    Text(store.t("Income", "收入")).tag(TransactionType.income)
                }
                .pickerStyle(.segmented)
                
                TextField(store.t("Name (English)", "名稱（英文）"), text: $nameEN)
                TextField(store.t("Name (Traditional Chinese)", "名稱（繁體中文）"), text: $nameZH)
                
                Section(store.t("Color", "顏色")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: 12) {
                        ForEach(CategoryColorOption.allCases, id: \.self) { option in
                            Circle()
                                .fill(option.color)
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: selectedColorName == option.rawValue ? 3 : 0)
                                        .padding(-3)
                                )
                                .onTapGesture { selectedColorName = option.rawValue }
                        }
                    }
                    .padding(.vertical, 6)
                }
                
                Section(store.t("Choose Icon", "選擇圖示")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 12) {
                        ForEach(availableIcons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .foregroundStyle(selectedIcon == icon ? CategoryColorOption.color(from: selectedColorName) : Color.primary)
                                .background(selectedIcon == icon ? CategoryColorOption.color(from: selectedColorName).opacity(0.2) : Color.clear)
                                .clipShape(Circle())
                                .onTapGesture { selectedIcon = icon }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle(store.t("New Category", "新增分類"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Add", "新增")) {
                        store.addCategory(nameEN: nameEN, nameZH: nameZH, icon: selectedIcon, type: type, colorName: selectedColorName)
                        dismiss()
                    }
                    .disabled(nameEN.isEmpty && nameZH.isEmpty)
                }
            }
        }
    }
}

// MARK: - TAB 2: Accounts Menu (With Balance Mask / Unmask + Custom Account Icons)
struct AccountsView: View {
    @EnvironmentObject var store: BudgetStore
    @AppStorage("isBalanceMasked") private var isBalanceMasked = false
    @State private var showTransfer = false
    @State private var showAddAccount = false
    
    var body: some View {
        NavigationStack {
            List {
                // Centered Net Worth Header
                Section {
                    VStack(spacing: 8) {
                        Text(store.t("Net Worth", "淨資產"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        
                        Text(isBalanceMasked
                             ? "\(store.currency) ••••••"
                             : String(format: "%@ %.2f", store.currency, store.netWorth))
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(isBalanceMasked ? Color.primary : (store.netWorth >= 0 ? Color.primary : Color.red))
                        
                        Button { showTransfer = true } label: {
                            Label(store.t("Transfer", "轉帳"), systemImage: "arrow.left.arrow.right.circle.fill")
                                .font(.headline)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color.accentColor)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.clear)
                
                // Account List with Mask/Unmask Button
                Section {
                    ForEach(store.accounts) { acc in
                        NavigationLink {
                            AccountDetailView(accountId: acc.id)
                        } label: {
                            HStack(spacing: 12) {
                                AccountIconView(icon: acc.icon, size: 32)
                                Text(acc.name)
                                    .font(.body.weight(.medium))
                                Spacer()
                                Text(isBalanceMasked
                                     ? "\(acc.currency) ••••"
                                     : String(format: "%@ %.2f", acc.currency, acc.balance))
                                    .bold()
                                    .foregroundStyle(isBalanceMasked ? Color.secondary : (acc.balance >= 0 ? Color.primary : Color.red))
                            }
                        }
                    }
                    .onMove { source, destination in
                        store.moveAccounts(from: source, to: destination)
                    }
                } header: {
                    HStack {
                        Text(store.t("My Accounts", "我的帳戶"))
                        Spacer()
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                isBalanceMasked.toggle()
                            }
                        } label: {
                            Label(
                                isBalanceMasked
                                    ? store.t("Show", "顯示餘額")
                                    : store.t("Hide", "隱藏餘額"),
                                systemImage: isBalanceMasked ? "eye.fill" : "eye.slash.fill"
                            )
                            .font(.caption.bold())
                            .textCase(nil)
                            .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .ledgerSwipeGesture(store: store)
            .navigationTitle(store.t("Accounts", "帳戶"))
            .undoToastHost(store: store)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddAccount = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showTransfer) { TransferSheet() }
            .sheet(isPresented: $showAddAccount) { AddAccountSheet() }
        }
    }
}

struct AccountDetailView: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    @AppStorage("isBalanceMasked") private var isBalanceMasked = false
    let accountId: UUID
    
    @State private var showEditSheet = false
    @State private var editingTransaction: TransactionRecord?
    
    var account: AccountItem? {
        store.accounts.first(where: { $0.id == accountId })
    }
    
    var accountTransactions: [TransactionRecord] {
        store.transactions(for: accountId)
    }
    
    var body: some View {
        Group {
            if let acc = account {
                List {
                    Section {
                        VStack(spacing: 8) {
                            AccountIconView(icon: acc.icon, size: 54)
                            Text(acc.name).font(.headline)
                            Text(isBalanceMasked
                                 ? "\(acc.currency) ••••••"
                                 : String(format: "%@ %.2f", acc.currency, acc.balance))
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(isBalanceMasked ? Color.primary : (acc.balance >= 0 ? Color.primary : Color.red))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    
                    Section(store.t("Transactions", "帳戶交易紀錄")) {
                        if accountTransactions.isEmpty {
                            Text(store.t("No transactions for this account yet.", "此帳戶暫無交易紀錄。"))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(accountTransactions) { tx in
                                let isIncomingTransfer = (tx.type == .transfer && tx.toAccountId == acc.id)
                                let sign = (tx.type == .income || isIncomingTransfer) ? "+" : "-"
                                let amountColor: Color = (tx.type == .income || isIncomingTransfer) ? .green : .red
                                
                                Button {
                                    editingTransaction = tx
                                } label: {
                                    HStack {
                                        Image(systemName: tx.categoryIcon)
                                            .foregroundStyle(tx.type == .transfer ? Color.blue : amountColor)
                                            .frame(width: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            if tx.type == .transfer {
                                                Text("\(store.accountName(for: tx.accountId)) → \(store.accountName(for: tx.toAccountId))")
                                                    .font(.body.weight(.medium))
                                                    .foregroundStyle(Color.primary)
                                            } else {
                                                Text(tx.subcategoryName != nil ? "\(tx.categoryName) • \(tx.subcategoryName!)" : tx.categoryName)
                                                    .font(.body.weight(.medium))
                                                    .foregroundStyle(Color.primary)
                                            }
                                            HStack(spacing: 6) {
                                                Text(tx.date.formatted(date: .abbreviated, time: .shortened))
                                                if tx.recurringPaymentId != nil {
                                                    Image(systemName: "repeat")
                                                }
                                                if !tx.note.isEmpty { Text("• \(tx.note)") }
                                            }
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text("\(sign)\(store.formatExactDecimal(tx.amount))")
                                            .bold()
                                            .foregroundStyle(amountColor)
                                    }
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button {
                                        withAnimation {
                                            _ = store.duplicateTransaction(tx, date: Date())
                                        }
                                    } label: {
                                        Label(store.t("Duplicate", "複製今日"), systemImage: "doc.on.doc.fill")
                                    }
                                    .tint(.blue)
                                }
                                .contextMenu {
                                    Button {
                                        editingTransaction = tx
                                    } label: {
                                        Label(store.t("Edit", "編輯"), systemImage: "pencil")
                                    }
                                    Button {
                                        withAnimation {
                                            _ = store.duplicateTransaction(tx, date: Date())
                                        }
                                    } label: {
                                        Label(store.t("Duplicate Today", "複製到今日"), systemImage: "doc.on.doc")
                                    }
                                    Divider()
                                    Button(role: .destructive) {
                                        store.deleteTransaction(tx)
                                    } label: {
                                        Label(store.t("Delete", "刪除"), systemImage: "trash")
                                    }
                                }
                            }
                            .onDelete { offsets in
                                for idx in offsets {
                                    store.deleteTransaction(accountTransactions[idx])
                                }
                            }
                        }
                    }
                }
                .navigationTitle(acc.name)
                .iOSInlineTitle()
                .undoToastHost(store: store)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(store.t("Edit", "編輯")) { showEditSheet = true }
                    }
                }
                .sheet(isPresented: $showEditSheet) {
                    EditAccountSheet(account: acc) { dismiss() }
                }
                .sheet(item: $editingTransaction) { tx in
                    EditTransactionSheet(record: tx)
                }
            }
        }
    }
}

struct EditAccountSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let originalAccount: AccountItem
    let onDeleted: () -> Void
    
    @State private var name: String
    @State private var icon: String
    @State private var currency: String
    @State private var balanceText: String
    @State private var showDeleteConfirm = false
    
    init(account: AccountItem, onDeleted: @escaping () -> Void) {
        self.originalAccount = account
        self.onDeleted = onDeleted
        _name = State(initialValue: account.name)
        _icon = State(initialValue: account.icon)
        _currency = State(initialValue: account.currency)
        _balanceText = State(initialValue: BudgetStore.shared.formatExactDecimal(account.balance))
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Account Info", "帳戶資料")) {
                    TextField(store.t("Account Name", "帳戶名稱"), text: $name)
                    Picker(store.t("Currency", "貨幣"), selection: $currency) {
                        ForEach(BudgetStore.supportedCurrencies, id: \.self) { cur in
                            Text(cur).tag(cur)
                        }
                    }
                    CalculatorAmountField(
                        text: $balanceText,
                        placeholder: "0.00",
                        currencyLabel: currency,
                        leadingLabel: store.t("Balance", "餘額"),
                        allowZeroOrNegative: true
                    )
                }
                
                // New Bank Badges + Emoji + Symbols Picker
                AccountIconPickerSection(selectedIcon: $icon)
                
                Section {
                    Button(role: .destructive) { showDeleteConfirm = true } label: {
                        Label(store.t("Delete Account", "刪除此帳戶"), systemImage: "trash")
                    }
                }
            }
            .navigationTitle(store.t("Edit Account", "編輯帳戶"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        var updated = originalAccount
                        updated.name = name
                        updated.icon = icon
                        updated.currency = currency
                        updated.balance = store.cleanDecimal(Double(balanceText) ?? originalAccount.balance)
                        store.updateAccount(updated)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || Double(balanceText) == nil)
                }
            }
            .alert(store.t("Delete this account?", "確定刪除此帳戶？"), isPresented: $showDeleteConfirm) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Delete", "刪除"), role: .destructive) {
                    store.deleteAccount(originalAccount)
                    dismiss()
                    onDeleted()
                }
            }
        }
    }
}

struct TransferSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    
    @State private var fromAccountId: UUID?
    @State private var toAccountId: UUID?
    @State private var amountText = ""
    @State private var note = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Picker(store.t("From Account", "轉出帳戶"), selection: $fromAccountId) {
                    ForEach(store.accounts) { acc in
                        Text("\(acc.name) (\(acc.currency))").tag(Optional(acc.id))
                    }
                }
                Picker(store.t("To Account", "轉入帳戶"), selection: $toAccountId) {
                    ForEach(store.accounts) { acc in
                        Text("\(acc.name) (\(acc.currency))").tag(Optional(acc.id))
                    }
                }
                CalculatorAmountField(
                    text: $amountText,
                    placeholder: "0.00",
                    currencyLabel: store.accountCurrency(for: fromAccountId),
                    showLeadingCurrency: true,
                    font: .title3.bold()
                )
                TextField(store.t("Note (Optional)", "備註（選填）"), text: $note)
            }
            .navigationTitle(store.t("Transfer Money", "帳戶轉帳"))
            .onAppear {
                fromAccountId = store.accounts.first?.id
                toAccountId = store.accounts.dropFirst().first?.id
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Confirm", "確認")) {
                        if let val = Double(amountText),
                           let fromId = fromAccountId,
                           let toId = toAccountId,
                           fromId != toId {
                            store.addTransaction(
                                type: .transfer,
                                amount: val,
                                categoryName: store.t("Transfer", "轉帳"),
                                categoryIcon: "arrow.left.arrow.right",
                                accountId: fromId,
                                toAccountId: toId,
                                note: note
                            )
                            dismiss()
                        }
                    }
                    .disabled(Double(amountText) == nil || fromAccountId == toAccountId)
                }
            }
        }
    }
}

struct AddAccountSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    
    @State private var name = ""
    @State private var balanceText = "0"
    @State private var currency = "HKD"
    @State private var icon = "brand:hsbc"
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Account Info", "帳戶資料")) {
                    TextField(store.t("Account Name", "帳戶名稱"), text: $name)
                    Picker(store.t("Currency", "貨幣"), selection: $currency) {
                        ForEach(BudgetStore.supportedCurrencies, id: \.self) { cur in
                            Text(cur).tag(cur)
                        }
                    }
                    CalculatorAmountField(
                        text: $balanceText,
                        placeholder: "0.00",
                        currencyLabel: currency,
                        leadingLabel: store.t("Initial Balance", "初始餘額"),
                        allowZeroOrNegative: true
                    )
                }
                
                // New Bank Badges + Emoji + Symbols Picker
                AccountIconPickerSection(selectedIcon: $icon)
            }
            .navigationTitle(store.t("New Account", "新增帳戶"))
            .onAppear { currency = store.currency }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        store.addAccount(
                            name: name,
                            icon: icon,
                            initialBalance: store.cleanDecimal(Double(balanceText) ?? 0),
                            currency: currency
                        )
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}

// MARK: - TAB 3: Transactions Menu (Calendar + Daily Grouping + Tap-to-Edit + Charts)
struct TransactionsView: View {
    private enum DateFilterScope {
        case thisMonth
        case allMonths
    }
    
    @EnvironmentObject var store: BudgetStore
    @State private var currentMonth = Date()
    @State private var selectedDate: Date? = nil
    @State private var editingTransaction: TransactionRecord? = nil
    @State private var showCharts = false
    @State private var showRecurringSheet = false
    @State private var searchText = ""
    @State private var showSearchBar = false
    @FocusState private var isSearchFieldFocused: Bool
    @State private var selectedTypeFilter: TransactionType? = nil
    @State private var selectedAccountFilterId: UUID? = nil
    @State private var dateScope: DateFilterScope? = nil
    @State private var duplicateToastMessage: String? = nil
    private let calendar = Calendar.current
    
    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private var isFilteringActive: Bool {
        !trimmedSearch.isEmpty || selectedTypeFilter != nil || selectedAccountFilterId != nil
    }
    
    private var isAllMonthsActive: Bool {
        if let scope = dateScope {
            return scope == .allMonths
        }
        return !trimmedSearch.isEmpty
    }
    
    var monthTransactions: [TransactionRecord] {
        store.activeLedgerTransactions
            .filter { calendar.isDate($0.date, equalTo: currentMonth, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }
    
    private struct PreparedSearch {
        let rawQuery: String
        let normalizedQuery: String
        let numericValue: Double?
        let accountLookup: [UUID: AccountItem]
    }
    
    private func makePreparedSearch() -> PreparedSearch {
        let query = trimmedSearch
        let normalized = query
            .replacingOccurrences(of: "HK$", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "HKD", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "A$", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let numeric = (!normalized.isEmpty ? Double(normalized) : nil).map { store.cleanDecimal($0) }
        let accLookup = Dictionary(uniqueKeysWithValues: store.accounts.map { ($0.id, $0) })
        return PreparedSearch(rawQuery: query, normalizedQuery: normalized, numericValue: numeric, accountLookup: accLookup)
    }
    
    private func matchesFilters(_ tx: TransactionRecord, using search: PreparedSearch) -> Bool {
        if let typeFilter = selectedTypeFilter, tx.type != typeFilter {
            return false
        }
        if let accId = selectedAccountFilterId,
           tx.accountId != accId && tx.toAccountId != accId {
            return false
        }
        let query = search.rawQuery
        if !query.isEmpty {
            let acc = search.accountLookup[tx.accountId]
            let accName = acc?.name ?? "-"
            let toAccName = tx.toAccountId.flatMap { search.accountLookup[$0]?.name } ?? ""
            let amountExact = store.formatExactDecimal(tx.amount)
            let cur = acc?.currency ?? store.currency
            let sym = store.currencySymbol(for: cur)
            let amountWithSym = "\(sym)\(amountExact)"
            let numericMatch: Bool = {
                guard let target = search.numericValue else { return false }
                return amountExact.localizedCaseInsensitiveContains(search.normalizedQuery)
                    || abs(store.cleanDecimal(tx.amount) - target) < 0.0001
            }()
            
            let textMatch = tx.note.localizedCaseInsensitiveContains(query)
                || tx.categoryName.localizedCaseInsensitiveContains(query)
                || (tx.subcategoryName?.localizedCaseInsensitiveContains(query) ?? false)
                || accName.localizedCaseInsensitiveContains(query)
                || toAccName.localizedCaseInsensitiveContains(query)
                || amountExact.localizedCaseInsensitiveContains(query)
                || amountWithSym.localizedCaseInsensitiveContains(query)
                || numericMatch
            if !textMatch {
                return false
            }
        }
        return true
    }
    
    var filteredMonthTransactions: [TransactionRecord] {
        let search = makePreparedSearch()
        return monthTransactions.filter { matchesFilters($0, using: search) }
    }
    
    var filteredTransactions: [TransactionRecord] {
        let search = makePreparedSearch()
        let base = isAllMonthsActive
            ? store.activeLedgerTransactions.sorted { $0.date > $1.date }
            : monthTransactions
        return base.filter { matchesFilters($0, using: search) }
    }
    
    var displayedTransactions: [TransactionRecord] {
        if !isAllMonthsActive, let selected = selectedDate {
            return filteredTransactions.filter { calendar.isDate($0.date, inSameDayAs: selected) }
        }
        return filteredTransactions
    }
    
    var groupedByDay: [(day: Date, items: [TransactionRecord])] {
        let dict = Dictionary(grouping: displayedTransactions) { tx in
            calendar.startOfDay(for: tx.date)
        }
        return dict.keys.sorted(by: >).map { day in
            (day: day, items: dict[day] ?? [])
        }
    }
    
    var summarySource: [TransactionRecord] {
        isFilteringActive ? filteredTransactions : monthTransactions
    }
    
    var summaryIncome: Double {
        summarySource.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }
    
    var summaryExpense: Double {
        summarySource.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if showSearchBar {
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            
                            TextField(
                                store.t("Search note, category, account, amount...", "搜尋備註、分類、帳戶或金額..."),
                                text: $searchText
                            )
                            .focused($isSearchFieldFocused)
                            .onAppear { isSearchFieldFocused = true }
                            .submitLabel(.search)
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .autocorrectionDisabled()
                            
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.pillBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        
                        Button(store.t("Cancel", "取消")) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                searchText = ""
                                isSearchFieldFocused = false
                                showSearchBar = false
                            }
                        }
                        .font(.subheadline)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.appBackground)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                if !isAllMonthsActive {
                    HStack {
                        Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(monthYearString(currentMonth)).font(.headline)
                        Spacer()
                        Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    
                    CalendarMonthGrid(
                        month: currentMonth,
                        transactions: isFilteringActive ? filteredMonthTransactions : monthTransactions,
                        selectedDate: $selectedDate
                    )
                    .padding(.horizontal, 8)
                    
                    if let selected = selectedDate {
                        HStack {
                            Text("\(store.t("Filtered:", "已篩選：")) \(selected.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption.bold())
                                .foregroundStyle(Color.accentColor)
                            Spacer()
                            Button(store.t("Show All", "顯示全部")) {
                                selectedDate = nil
                            }
                            .font(.caption.bold())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.accentColor.opacity(0.1))
                    }
                }
                
                HStack {
                    SummaryMetric(title: store.t("Income", "收入"), amountText: store.formatExactDecimal(summaryIncome), color: .green)
                    Divider().frame(height: 32)
                    SummaryMetric(title: store.t("Expense", "支出"), amountText: store.formatExactDecimal(summaryExpense), color: .red)
                    Divider().frame(height: 32)
                    SummaryMetric(title: store.t("Balance", "結餘"), amountText: store.formatExactDecimal(summaryIncome - summaryExpense), color: .primary)
                }
                .padding(.vertical, 10)
                .background(Color.cardBackground)
                
                // Quick Type / Account / Scope Filter Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterTypeChip(label: store.t("All", "全部"), value: nil, activeColor: .accentColor)
                        filterTypeChip(label: store.t("Expense", "支出"), value: .expense, activeColor: .red)
                        filterTypeChip(label: store.t("Income", "收入"), value: .income, activeColor: .green)
                        filterTypeChip(label: store.t("Transfer", "轉帳"), value: .transfer, activeColor: .blue)
                        
                        Divider().frame(height: 20)
                        
                        Menu {
                            Button {
                                selectedAccountFilterId = nil
                            } label: {
                                if selectedAccountFilterId == nil {
                                    Label(store.t("All Accounts", "全部帳戶"), systemImage: "checkmark")
                                } else {
                                    Text(store.t("All Accounts", "全部帳戶"))
                                }
                            }
                            Divider()
                            ForEach(store.accounts) { acc in
                                Button {
                                    selectedAccountFilterId = acc.id
                                } label: {
                                    if selectedAccountFilterId == acc.id {
                                        Label(acc.name, systemImage: "checkmark")
                                    } else {
                                        Text(acc.name)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "creditcard")
                                    .font(.caption2)
                                Text(selectedAccountFilterId.map { store.accountName(for: $0) } ?? store.t("Account", "帳戶"))
                                    .font(.caption.bold())
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selectedAccountFilterId != nil ? Color.accentColor : Color.pillBackground)
                            .foregroundStyle(selectedAccountFilterId != nil ? Color.white : Color.primary)
                            .clipShape(Capsule())
                        }
                        
                        if isFilteringActive {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    dateScope = isAllMonthsActive ? .thisMonth : .allMonths
                                    if isAllMonthsActive {
                                        selectedDate = nil
                                    }
                                }
                            } label: {
                                Label(
                                    isAllMonthsActive ? store.t("All Months", "全部月份") : store.t("This Month", "本月"),
                                    systemImage: "calendar"
                                )
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isAllMonthsActive ? Color.orange.opacity(0.2) : Color.pillBackground)
                                .foregroundStyle(isAllMonthsActive ? Color.orange : Color.primary)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    resetFilters()
                                }
                            } label: {
                                Label(store.t("Reset", "重設"), systemImage: "xmark.circle.fill")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.gray.opacity(0.18))
                                    .foregroundStyle(.secondary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                
                if isFilteringActive {
                    HStack {
                        Text(store.t(
                            "\(displayedTransactions.count) matching record(s)" + (isAllMonthsActive ? " (All Months)" : " (This Month)"),
                            "找到 \(displayedTransactions.count) 筆符合紀錄" + (isAllMonthsActive ? "（全部月份）" : "（本月）")
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 4)
                }
                
                if let toast = duplicateToastMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc.fill")
                        Text(toast)
                            .font(.caption.bold())
                        Spacer()
                    }
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.12))
                    .transition(.opacity)
                }
                
                List {
                    if groupedByDay.isEmpty {
                        Text(isFilteringActive
                             ? store.t("No matching records found.", "找不到符合篩選條件的紀錄。")
                             : store.t("No records found.", "暫無紀錄。"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(groupedByDay, id: \.day) { group in
                            let dayInc = group.items.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
                            let dayExp = group.items.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
                            
                            Section {
                                ForEach(group.items) { tx in
                                    Button {
                                        editingTransaction = tx
                                    } label: {
                                        HStack {
                                            Image(systemName: tx.categoryIcon)
                                                .foregroundStyle(colorFor(tx.type))
                                                .frame(width: 28)
                                            
                                            VStack(alignment: .leading, spacing: 2) {
                                                if tx.type == .transfer {
                                                    Text("\(store.accountName(for: tx.accountId)) → \(store.accountName(for: tx.toAccountId))")
                                                        .font(.body.weight(.medium))
                                                        .foregroundStyle(Color.primary)
                                                } else {
                                                    Text(tx.subcategoryName != nil ? "\(tx.categoryName) • \(tx.subcategoryName!)" : tx.categoryName)
                                                        .font(.body.weight(.medium))
                                                        .foregroundStyle(Color.primary)
                                                }
                                                
                                                HStack(spacing: 6) {
                                                    Text(store.accountName(for: tx.accountId))
                                                    Text("• \(tx.date.formatted(date: .omitted, time: .shortened))")
                                                    if tx.recurringPaymentId != nil {
                                                        Image(systemName: "repeat")
                                                    }
                                                    if !tx.note.isEmpty { Text("• \(tx.note)") }
                                                }
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            }
                                            
                                            Spacer()
                                            
                                            Text("\(tx.type == .expense ? "-" : (tx.type == .income ? "+" : ""))\(store.formatExactDecimal(tx.amount))")
                                                .bold()
                                                .foregroundStyle(colorFor(tx.type))
                                        }
                                    }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        Button {
                                            duplicateToday(tx)
                                        } label: {
                                            Label(store.t("Duplicate", "複製今日"), systemImage: "doc.on.doc.fill")
                                        }
                                        .tint(.blue)
                                    }
                                    .contextMenu {
                                        Button {
                                            editingTransaction = tx
                                        } label: {
                                            Label(store.t("Edit", "編輯"), systemImage: "pencil")
                                        }
                                        Button {
                                            duplicateToday(tx)
                                        } label: {
                                            Label(store.t("Duplicate Today", "複製到今日"), systemImage: "doc.on.doc")
                                        }
                                        Divider()
                                        Button(role: .destructive) {
                                            store.deleteTransaction(tx)
                                        } label: {
                                            Label(store.t("Delete", "刪除"), systemImage: "trash")
                                        }
                                    }
                                }
                                .onDelete { offsets in
                                    for idx in offsets {
                                        store.deleteTransaction(group.items[idx])
                                    }
                                }
                            } header: {
                                HStack {
                                    Text(group.day.formatted(date: .abbreviated, time: .omitted))
                                        .font(.caption.bold())
                                    Spacer()
                                    if dayInc > 0 {
                                        Text("+\(store.formatExactDecimal(dayInc))")
                                            .font(.caption.bold())
                                            .foregroundStyle(.green)
                                    }
                                    if dayExp > 0 {
                                        Text("-\(store.formatExactDecimal(dayExp))")
                                            .font(.caption.bold())
                                            .foregroundStyle(.red)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
            .onChange(of: searchText) { _, _ in
                if !isFilteringActive {
                    dateScope = nil
                }
            }
            .onChange(of: selectedTypeFilter) { _, _ in
                if !isFilteringActive {
                    dateScope = nil
                }
            }
            .onChange(of: selectedAccountFilterId) { _, _ in
                if !isFilteringActive {
                    dateScope = nil
                }
            }
            .ledgerSwipeGesture(store: store)
            .navigationTitle(store.t("Transactions", "收支明細"))
            .iOSInlineTitle()
            .undoToastHost(store: store)
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .topBarLeading) {
                    searchToggleButton
                }
                #else
                ToolbarItem(placement: .navigation) {
                    searchToggleButton
                }
                #endif
                ToolbarItem(placement: .principal) {
                    LedgerBanner()
                }
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 14) {
                        Button { showRecurringSheet = true } label: {
                            Image(systemName: "repeat.circle.fill")
                        }
                        Button { showCharts = true } label: {
                            Image(systemName: "chart.pie.fill")
                        }
                    }
                }
            }
            .sheet(item: $editingTransaction) { tx in
                EditTransactionSheet(record: tx)
            }
            .sheet(isPresented: $showCharts) {
                SpendingChartView(initialMonth: currentMonth)
            }
            .sheet(isPresented: $showRecurringSheet) {
                NavigationStack {
                    RecurringPaymentsView(showDoneButton: true)
                }
            }
        }
    }
    
    private var searchToggleButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                if showSearchBar {
                    isSearchFieldFocused = false
                }
                showSearchBar.toggle()
            }
        } label: {
            Image(systemName: !trimmedSearch.isEmpty ? "magnifyingglass.circle.fill" : "magnifyingglass")
                .foregroundStyle((showSearchBar || !trimmedSearch.isEmpty) ? Color.accentColor : Color.primary)
        }
        .accessibilityLabel(store.t("Search", "搜尋"))
    }
    
    private func filterTypeChip(label: String, value: TransactionType?, activeColor: Color) -> some View {
        let isActive = (selectedTypeFilter == value)
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTypeFilter = value
            }
        } label: {
            Text(label)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isActive ? activeColor : Color.pillBackground)
                .foregroundStyle(isActive ? Color.white : Color.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
    
    private func resetFilters() {
        searchText = ""
        isSearchFieldFocused = false
        showSearchBar = false
        selectedTypeFilter = nil
        selectedAccountFilterId = nil
        dateScope = nil
    }
    
    private func duplicateToday(_ tx: TransactionRecord) {
        if let _ = store.duplicateTransaction(tx, date: Date()) {
            let label = tx.type == .transfer
                ? store.t("Transfer", "轉帳")
                : (tx.subcategoryName.map { "\(tx.categoryName) • \($0)" } ?? tx.categoryName)
            withAnimation(.easeInOut(duration: 0.2)) {
                duplicateToastMessage = store.t(
                    "Duplicated \"\(label)\" to today!",
                    "已複製「\(label)」到今日！"
                )
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    duplicateToastMessage = nil
                }
            }
        }
    }
    
    func colorFor(_ type: TransactionType) -> Color {
        switch type {
        case .income: return .green
        case .expense: return .red
        case .transfer: return .blue
        }
    }
    
    func changeMonth(_ delta: Int) {
        if let newDate = calendar.date(byAdding: .month, value: delta, to: currentMonth) {
            currentMonth = newDate
            selectedDate = nil
        }
    }
    
    private static let monthYearEN: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMMM yyyy"
        return df
    }()
    
    private static let monthYearZH: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy年 M月"
        return df
    }()
    
    func monthYearString(_ date: Date) -> String {
        let df = store.language == .english ? Self.monthYearEN : Self.monthYearZH
        return df.string(from: date)
    }
}

// MARK: - Edit Transaction Detail Sheet (Supports Changing Expense / Income / Transfer)
struct EditTransactionSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let originalRecord: TransactionRecord
    
    @State private var type: TransactionType
    @State private var amountText: String
    @State private var selectedCategoryName: String
    @State private var selectedCategoryIcon: String
    @State private var selectedSubcategory: String
    @State private var accountId: UUID
    @State private var toAccountId: UUID?
    @State private var date: Date
    @State private var note: String
    @State private var showDeleteConfirm = false
    @State private var showMakeRecurring = false
    
    init(record: TransactionRecord) {
        self.originalRecord = record
        let store = BudgetStore.shared
        let matchedCat = store.categories.first(where: {
            $0.type == record.type && ($0.nameEN == record.categoryName || $0.nameZH == record.categoryName)
        })
        _type = State(initialValue: record.type)
        _amountText = State(initialValue: store.formatExactDecimal(record.amount))
        _selectedCategoryName = State(initialValue: matchedCat?.localizedName(store.language) ?? record.categoryName)
        _selectedCategoryIcon = State(initialValue: matchedCat?.icon ?? record.categoryIcon)
        _selectedSubcategory = State(initialValue: record.subcategoryName ?? "")
        _accountId = State(initialValue: record.accountId)
        _toAccountId = State(initialValue: record.toAccountId ?? store.accounts.first(where: { $0.id != record.accountId })?.id)
        _date = State(initialValue: record.date)
        _note = State(initialValue: record.note)
    }
    
    var matchingCategories: [CategoryItem] {
        store.categories.filter { $0.type == type }
    }
    
    var activeCategory: CategoryItem? {
        matchingCategories.first(where: {
            $0.nameEN == selectedCategoryName || $0.nameZH == selectedCategoryName
        })
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // Transaction Type Switcher + Amount
                Section(store.t("Type & Amount", "類型與金額")) {
                    Picker(store.t("Type", "類型"), selection: $type) {
                        Text(store.t("Expense (-)", "支出 (-)")).tag(TransactionType.expense)
                        Text(store.t("Income (+)", "收入 (+)")).tag(TransactionType.income)
                        Text(store.t("Transfer (⇄)", "轉帳 (⇄)")).tag(TransactionType.transfer)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _, newType in
                        if newType == .transfer {
                            selectedCategoryName = store.t("Transfer", "轉帳")
                            selectedCategoryIcon = "arrow.left.arrow.right"
                            selectedSubcategory = ""
                            if toAccountId == nil || toAccountId == accountId {
                                toAccountId = store.accounts.first(where: { $0.id != accountId })?.id
                            }
                        } else if let firstCat = store.categories.first(where: { $0.type == newType }) {
                            // Keep existing category if it already matches the new type, otherwise pick the first one
                            let alreadyMatches = store.categories.contains(where: {
                                $0.type == newType && ($0.nameEN == selectedCategoryName || $0.nameZH == selectedCategoryName)
                            })
                            if !alreadyMatches {
                                selectedCategoryName = firstCat.localizedName(store.language)
                                selectedCategoryIcon = firstCat.icon
                                selectedSubcategory = ""
                            }
                        }
                    }
                    
                    CalculatorAmountField(
                        text: $amountText,
                        placeholder: "0.00",
                        currencyLabel: store.accountCurrency(for: accountId),
                        showLeadingCurrency: true,
                        font: .title3.bold()
                    )
                }
                
                if type == .transfer {
                    Section(store.t("Transfer Accounts", "轉帳帳戶")) {
                        Picker(store.t("From Account", "轉出帳戶"), selection: $accountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(acc.id)
                            }
                        }
                        Picker(store.t("To Account", "轉入帳戶"), selection: $toAccountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(Optional(acc.id))
                            }
                        }
                    }
                } else {
                    Section(store.t("Category & Account", "分類與帳戶")) {
                        Picker(store.t("Category", "分類"), selection: $selectedCategoryName) {
                            ForEach(matchingCategories) { cat in
                                Label(cat.localizedName(store.language), systemImage: cat.icon)
                                    .tag(cat.localizedName(store.language))
                            }
                        }
                        .onChange(of: selectedCategoryName) { _, newName in
                            if let cat = matchingCategories.first(where: { $0.localizedName(store.language) == newName }) {
                                selectedCategoryIcon = cat.icon
                                if !cat.subcategories.contains(selectedSubcategory) {
                                    selectedSubcategory = ""
                                }
                            }
                        }
                        
                        if let subs = activeCategory?.subcategories, !subs.isEmpty {
                            Picker(store.t("Subcategory", "子分類"), selection: $selectedSubcategory) {
                                Text(store.t("None", "無")).tag("")
                                ForEach(subs, id: \.self) { sub in
                                    Text(sub).tag(sub)
                                }
                            }
                        }
                        
                        Picker(type == .income ? store.t("Receiving Account", "入帳帳戶") : store.t("Payment Account", "付款帳戶"), selection: $accountId) {
                            ForEach(store.accounts) { acc in
                                Text("\(acc.name) (\(acc.currency))").tag(acc.id)
                            }
                        }
                    }
                }
                
                Section(store.t("Date & Note", "日期與備註")) {
                    DatePicker(store.t("Date", "日期"), selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField(store.t("Note", "備註"), text: $note)
                }
                
                Section {
                    if originalRecord.recurringPaymentId != nil {
                        Label(store.t("Created by a recurring payment", "由定期收支自動建立"), systemImage: "repeat.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Button {
                            showMakeRecurring = true
                        } label: {
                            Label(store.t("Make Recurring", "設為定期收支"), systemImage: "repeat.circle")
                        }
                        
                        Button {
                            store.duplicateTransaction(originalRecord, date: Date())
                            dismiss()
                        } label: {
                            Label(store.t("Duplicate Today", "複製到今日"), systemImage: "doc.on.doc")
                        }
                    }
                }
                
                Section {
                    Button(role: .destructive) { showDeleteConfirm = true } label: {
                        Label(store.t("Delete Record", "刪除此紀錄"), systemImage: "trash")
                    }
                }
            }
            .sheet(isPresented: $showMakeRecurring) {
                AddEditRecurringPaymentSheet(seedTransaction: originalRecord)
            }
            .navigationTitle(store.t("Edit Record", "編輯紀錄"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        guard let val = Double(amountText), val > 0 else { return }
                        var updated = originalRecord
                        updated.type = type
                        updated.amount = store.cleanDecimal(val)
                        updated.categoryName = (type == .transfer) ? store.t("Transfer", "轉帳") : selectedCategoryName
                        updated.categoryIcon = (type == .transfer) ? "arrow.left.arrow.right" : selectedCategoryIcon
                        updated.subcategoryName = (type == .transfer || selectedSubcategory.isEmpty) ? nil : selectedSubcategory
                        updated.accountId = accountId
                        updated.toAccountId = (type == .transfer) ? toAccountId : nil
                        updated.date = date
                        updated.note = note
                        store.updateTransaction(originalRecord, with: updated)
                        dismiss()
                    }
                    .disabled(
                        Double(amountText) == nil ||
                        (Double(amountText) ?? 0) <= 0 ||
                        (type == .transfer && (toAccountId == nil || accountId == toAccountId))
                    )
                }
            }
            .alert(store.t("Delete this record?", "確定刪除此紀錄？"), isPresented: $showDeleteConfirm) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Delete", "刪除"), role: .destructive) {
                    store.deleteTransaction(originalRecord)
                    dismiss()
                }
            }
        }
    }
}

struct SummaryMetric: View {
    let title: String
    let amountText: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(amountText)
                .font(.subheadline.bold())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

struct CalendarMonthGrid: View {
    @EnvironmentObject var store: BudgetStore
    let month: Date
    let transactions: [TransactionRecord]
    @Binding var selectedDate: Date?
    
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
    
    var daysInMonth: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) else {
            return []
        }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth) - 1
        var days: [Date?] = Array(repeating: nil, count: firstWeekday)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                days.append(date)
            }
        }
        return days
    }
    
    var body: some View {
        VStack(spacing: 4) {
            HStack {
                ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { wd in
                    Text(wd).font(.caption2.bold()).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(daysInMonth.enumerated()), id: \.offset) { _, date in
                    if let date = date {
                        let dayTxs = transactions.filter { calendar.isDate($0.date, inSameDayAs: date) }
                        let inc = dayTxs.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
                        let exp = dayTxs.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
                        let isSelected = selectedDate != nil && calendar.isDate(date, inSameDayAs: selectedDate!)
                        
                        VStack(spacing: 1) {
                            Text("\(calendar.component(.day, from: date))")
                                .font(.caption2.bold())
                            if inc > 0 {
                                Text("+\(store.formatExactDecimal(inc))")
                                    .font(.system(size: 8))
                                    .foregroundStyle(.green)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                            }
                            if exp > 0 {
                                Text("-\(store.formatExactDecimal(exp))")
                                    .font(.system(size: 8))
                                    .foregroundStyle(.red)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                            }
                        }
                        .frame(height: 40, alignment: .top)
                        .frame(maxWidth: .infinity)
                        .background(
                            isSelected
                            ? Color.accentColor.opacity(0.35)
                            : (calendar.isDateInToday(date) ? Color.accentColor.opacity(0.12) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
                        )
                        .cornerRadius(6)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedDate = isSelected ? nil : date
                        }
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }
        }
    }
}

// MARK: - TAB 4: Settings Menu (Preferences, Budget Switch, Shortcuts, Backup/Import)
struct SettingsView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var showResetAlert = false
    @State private var newLedgerName = ""
    
    @State private var showBackupExporter = false
    @State private var showBackupImporter = false
    @State private var backupDocument = BudgetBackupDocument()
    @State private var backupStatusMessage = ""
    @State private var showBackupAlert = false
    
    var currentMonthExpense: Double {
        let cal = Calendar.current
        return store.activeLedgerTransactions
            .filter { $0.type == .expense && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Preferences", "偏好設定")) {
                    Picker(store.t("Language", "語言"), selection: $store.language) {
                        ForEach(AppLanguage.allCases, id: \.self) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .onChange(of: store.language) { _, _ in store.save() }
                    
                    Picker(store.t("Theme", "主題模式"), selection: $store.theme) {
                        Text(store.t("System", "跟隨系統")).tag(AppTheme.system)
                        Text(store.t("Light", "淺色模式")).tag(AppTheme.light)
                        Text(store.t("Dark", "深色模式")).tag(AppTheme.dark)
                    }
                    .onChange(of: store.theme) { _, _ in store.save() }
                    
                    Picker(store.t("Default Currency", "預設貨幣"), selection: $store.currency) {
                        ForEach(BudgetStore.supportedCurrencies, id: \.self) { cur in
                            Text(cur).tag(cur)
                        }
                    }
                    .onChange(of: store.currency) { _, _ in store.save() }
                }
                
                Section(store.t("Monthly Budget", "每月預算")) {
                    Toggle(store.t("Enable Monthly Budget", "啟用每月預算"), isOn: $store.isMonthlyBudgetEnabled)
                        .onChange(of: store.isMonthlyBudgetEnabled) { _, _ in store.save() }
                    
                    if store.isMonthlyBudgetEnabled {
                        CalculatorAmountField(
                            text: Binding(
                                get: { store.formatExactDecimal(store.monthlyBudget) },
                                set: { newValue in
                                    if let val = Double(newValue), val > 0 {
                                        store.monthlyBudget = store.cleanDecimal(val)
                                        store.save()
                                    }
                                }
                            ),
                            placeholder: "10000",
                            currencyLabel: store.currency,
                            leadingLabel: store.t("Target Limit", "預算上限")
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            ProgressView(value: min(currentMonthExpense, store.monthlyBudget), total: max(store.monthlyBudget, 1))
                                .tint(currentMonthExpense > store.monthlyBudget ? .red : .green)
                            Text("\(store.t("Spent this month:", "本月已支出：")) \(store.currency) \(store.formatExactDecimal(currentMonthExpense)) / \(store.formatExactDecimal(store.monthlyBudget))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                
                Section(store.t("Recurring Payments", "定期收支")) {
                    NavigationLink {
                        RecurringPaymentsView()
                    } label: {
                        HStack {
                            Label(store.t("Manage Recurring Payments", "管理定期收支"), systemImage: "repeat.circle.fill")
                            Spacer()
                            let activeCount = store.activeLedgerRecurringPayments.filter { $0.isActive }.count
                            if activeCount > 0 {
                                Text("\(activeCount)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundStyle(Color.accentColor)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                
                Section(store.t("Payment Capture & Shortcuts", "付款擷取與捷徑")) {
                    NavigationLink {
                        PaymentCaptureSettingsView()
                    } label: {
                        Label(store.t("Auto-Record Setup", "自動記帳設定"), systemImage: "bell.badge.fill")
                    }
                    
                    NavigationLink {
                        ShortcutRulesView()
                    } label: {
                        HStack {
                            Label(store.t("Shortcut Classification Rules", "捷徑自動分類規則"), systemImage: "slider.horizontal.3")
                            Spacer()
                            let enabledCount = store.shortcutRules.filter { $0.isEnabled }.count
                            if enabledCount > 0 {
                                Text("\(enabledCount)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundStyle(Color.accentColor)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                
                Section(store.t("Ledgers", "帳本管理")) {
                    ForEach(store.ledgers) { ledger in
                        HStack {
                            Label(ledger.name, systemImage: ledger.icon)
                            Spacer()
                            if ledger.id == store.activeLedgerId {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.activeLedgerId = ledger.id
                            store.save()
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            store.deleteLedger(store.ledgers[idx])
                        }
                    }
                    
                    HStack {
                        TextField(store.t("New ledger name...", "新增帳本名稱..."), text: $newLedgerName)
                        Button {
                            store.addLedger(name: newLedgerName)
                            newLedgerName = ""
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title3)
                        }
                        .disabled(newLedgerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Label(store.t("Local Auto-Saved JSON", "本機自動儲存檔案"), systemImage: "internaldrive.fill")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(store.localBackupExists ? store.t("Ready", "已同步") : store.t("Pending", "未建立"))
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background((store.localBackupExists ? Color.green : Color.orange).opacity(0.15))
                                .foregroundStyle(store.localBackupExists ? .green : .orange)
                                .clipShape(Capsule())
                        }
                        Text("Documents/BudgetTrackerData.json • \(store.transactions.count) \(store.t("records", "筆紀錄"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let modDate = store.localBackupModifiedDate {
                            Text(store.t("Last saved: ", "最後儲存：") + modDate.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    
                    Button {
                        if let data = store.createFullBackupData() {
                            backupDocument = BudgetBackupDocument(data: data)
                            showBackupExporter = true
                        }
                    } label: {
                        Label(store.t("Export Full Backup (.json)", "匯出完整備份 (.json)"), systemImage: "arrow.up.doc.fill")
                    }
                    
                    Button {
                        showBackupImporter = true
                    } label: {
                        Label(store.t("Import Full Backup (.json)", "匯入完整備份 (.json)"), systemImage: "arrow.down.doc.fill")
                    }
                    
                    if store.localBackupExists {
                        Button {
                            if store.reloadFromLocalDocumentsFile() {
                                backupStatusMessage = store.t(
                                    "Reloaded from Documents/BudgetTrackerData.json (\(store.transactions.count) transactions).",
                                    "已從 Documents/BudgetTrackerData.json 重新載入（共 \(store.transactions.count) 筆交易）。"
                                )
                            } else {
                                backupStatusMessage = store.t(
                                    "Could not read Documents/BudgetTrackerData.json.",
                                    "無法讀取 Documents/BudgetTrackerData.json。"
                                )
                            }
                            showBackupAlert = true
                        } label: {
                            Label(store.t("Reload Local BudgetTrackerData.json", "重新載入本機 BudgetTrackerData.json"), systemImage: "arrow.clockwise")
                        }
                    }
                    
                    ShareLink(item: store.exportCSV(), preview: SharePreview("BudgetExport.csv")) {
                        Label(store.t("Export Transactions (CSV)", "匯出收支明細 (CSV)"), systemImage: "tablecells")
                    }
                    
                    Button(role: .destructive) { showResetAlert = true } label: {
                        Label(store.t("Reset All Data", "重設所有資料"), systemImage: "trash")
                    }
                } header: {
                    Text(store.t("Backup & Migration", "完整備份與還原"))
                }
            }
            .navigationTitle(store.t("Settings", "設定"))
            .undoToastHost(store: store)
            .alert(store.t("Reset all data?", "確定重設所有資料？"), isPresented: $showResetAlert) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Reset", "重設"), role: .destructive) { store.resetAllData() }
            }
            .fileExporter(
                isPresented: $showBackupExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: "MyBudgetBackup_\(Date().formatted(.iso8601.year().month().day()))"
            ) { result in
                switch result {
                case .success:
                    backupStatusMessage = store.t("Backup exported successfully! Save it to iCloud Drive or AirDrop it to your new iPhone.", "備份匯出成功！你可儲存至 iCloud Drive 或 AirDrop 到新手機。")
                case .failure(let error):
                    backupStatusMessage = store.t("Export failed: ", "匯出失敗：") + error.localizedDescription
                }
                showBackupAlert = true
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    do {
                        try store.importFullBackup(from: url)
                        backupStatusMessage = store.t("Backup restored! All accounts, categories, ledgers, and transactions have been imported.", "備份還原成功！所有帳戶、分類、帳本及收支紀錄已完整匯入。")
                    } catch {
                        backupStatusMessage = store.t("Invalid backup file: ", "備份檔案格式錯誤：") + error.localizedDescription
                    }
                case .failure(let error):
                    backupStatusMessage = store.t("Import failed: ", "匯入失敗：") + error.localizedDescription
                }
                showBackupAlert = true
            }
            .alert(store.t("Backup Status", "備份狀態"), isPresented: $showBackupAlert) {
                Button(store.t("OK", "確定"), role: .cancel) {}
            } message: {
                Text(backupStatusMessage)
            }
        }
    }
}

// MARK: - Payment Capture & iOS 27 Shortcut Setup View
struct PaymentCaptureSettingsView: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.openURL) private var openURL
    @State private var lastTestResult = ""
    private let iCloudShortcutURL = "https://www.icloud.com/shortcuts/5833d3ea3e57489993e35af291097e83"
    private func triggerTestNotification(app: String, title: String, subtitle: String, body: String) {
        store.requestNotificationPermission()
        let previousTopPending = store.pendingTransactions.first
        let previousTxIds = Set(store.transactions.map { $0.id })
        lastTestResult = store.capturePaymentNotification(
            appName: app,
            title: title,
            subtitle: subtitle,
            body: body,
            forcePending: true,
            sendSyncNotification: false
        )
        if let newTx = store.transactions.first(where: { !previousTxIds.contains($0.id) }) {
            let byRule = lastTestResult.contains("Auto-Confirmed by Rule") || lastTestResult.contains("已依規則自動確認入帳")
            Task {
                await store.deliverAutoRecordedNotification(for: newTx, autoConfirmedByRule: byRule)
            }
        } else if let latestPending = store.pendingTransactions.first,
                  latestPending.id != previousTopPending?.id ||
                  latestPending.note != previousTopPending?.note ||
                  latestPending.accountId != previousTopPending?.accountId ||
                  latestPending.type != previousTopPending?.type {
            Task {
                await store.deliverPendingNotification(for: latestPending)
            }
        }
    }
    var body: some View {
        Form {
            Section(store.t("Capture Settings", "擷取設定")) {
                Toggle(store.t("Auto-Save Immediately (Skip Pending)", "擷取後直接入帳（跳過待確認區）"), isOn: $store.isAutoSaveCapturedPayments)
                    .onChange(of: store.isAutoSaveCapturedPayments) { _, _ in store.save() }
                
                Toggle(store.t("Notify When Captured", "擷取時發送通知"), isOn: $store.notifyOnAutoCapture)
                    .onChange(of: store.notifyOnAutoCapture) { _, newValue in
                        if newValue { store.requestNotificationPermission() }
                        store.save()
                    }
                
                NavigationLink {
                    IgnoredNotificationsLogView()
                } label: {
                    HStack {
                        Label(store.t("Ignored Notifications Log", "已略過通知紀錄"), systemImage: "hand.raised.slash")
                        Spacer()
                        if !store.ignoredNotifications.isEmpty {
                            Text("\(store.ignoredNotifications.count)")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.15))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            
            Section(store.t("Apple Shortcuts", "Apple 捷徑")) {
                Button {
                    if let url = URL(string: iCloudShortcutURL) {
                        openURL(url)
                    }
                } label: {
                    Label(
                        store.t("Get My Saved iCloud Shortcut", "取得Apple 捷徑建立自動記帳"),
                        systemImage: "plus.app.fill"
                    )
                    .font(.headline)
                }
                
                .listRowBackground(Color.clear)
            }
            
            Section(store.t("iOS 27 Auto-Record Setup Guide", "iOS 27 自動記帳設定指南")) {
                Text(store.t(
                    """
                    1. Tap "Get My Saved iCloud Shortcut" above, then tap "Get Shortcut" → "Add Shortcut" to install "Log Payment Notification".
                    2. Open the Apple Shortcuts app → "All Shortcuts", long-press "Log Payment Notification", and tap "Edit".
                    3. Under the "Notification" trigger, tap (+) and select your payment apps, for example:
                       • Wallet (for Octopus & Apple Pay)
                       • HSBC HK
                       • PayMe
                    4. Make sure "Automation" is ON, "Notify When Run" is OFF, and no text filters are added.
                    5. The first time it runs, tap "Always Allow".
                    6. Captured payments will appear in your Main Menu Pending Area and pop up a notification banner—long-press the banner to Confirm or Decline, or tap to edit!
                    """,
                    """
                    1. 點擊上方「取得Apple 捷徑建立自動記帳」，點「取得捷徑」→「加入捷徑」，即可加入「Log Payment Notification」。
                    2. 開啟 Apple「捷徑」App →「所有捷徑」，長按「Log Payment Notification」並選擇「編輯」。
                    3. 在「通知」觸發中點擊「＋」，選擇你想自動記帳的 App，例如：
                       • 銀包 / 錢包 (Wallet)（支援八達通及 Apple Pay）
                       • HSBC HK
                       • PayMe
                    4. 確認「自動化」已開啟、「執行時通知」已關閉，並且沒有加入篩選條件。
                    5. 首次執行詢問分享資料權限時，選擇「永遠允許」。
                    6. 擷取到的交易會自動加入主頁「待確認交易」區並彈出通知——長按通知即可直接確認或忽略，或點擊開啟編輯帳戶與分類！
                    """
                ))
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            
            ShortcutRuleTestSection()
            
            Section(store.t("Test Auto-Capture", "測試付款通知")) {
                Button("Test Octopus Bus (-$4.3)") {
                    triggerTestNotification(app: "銀包", title: "八達通", subtitle: "巴士：HK$4.3", body: "你的新餘額為HK$53.30。")
                }
                Button("Test Octopus Minibus (-$4.2)") {
                    triggerTestNotification(app: "銀包", title: "八達通", subtitle: "巴士：HK$4.2", body: "你的新餘額為HK$49.10。")
                }
                Button("Test HSBC Apple Pay (-$94.3)") {
                    triggerTestNotification(app: "銀包", title: "HSBC", subtitle: "Keeta", body: "HK$94.3")
                }
                Button("Test PayMe Received (+$200)") {
                    triggerTestNotification(app: "PayMe", title: "PayMe", subtitle: "", body: "A向您轉賬港幣200.00元，轉賬訊息為Dinner。")
                }
                Button("Test HSBC DDA Expense (-$25)") {
                    triggerTestNotification(app: "HSBC HK", title: "您已完成一筆轉賬", subtitle: "", body: "您已於2026-12-03透過直接付款授權指示從您的戶口轉賬HKD$25.00")
                }
                
                if !lastTestResult.isEmpty {
                    Text(lastTestResult)
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                }
            }
        }
        .navigationTitle(store.t("Payment Capture", "付款擷取"))
        .iOSInlineTitle()
    }
}
// MARK: - Branded HK Bank / E-Wallet Real Icons, Custom Emoji & SF Symbol Renderer
struct AccountBrandStyle {
    let key: String
    let label: String
    let shortText: String
    let bgColor: Color
    let textColor: Color
    let appStoreId: String?
    let country: String
    
    var assetName: String {
        key.replacingOccurrences(of: "brand:", with: "icon_")
    }
    
    static let all: [AccountBrandStyle] = [
        AccountBrandStyle(key: "brand:hsbc", label: "HSBC", shortText: "HSBC", bgColor: Color(red: 0.85, green: 0.08, blue: 0.12), textColor: .white, appStoreId: "1164066737", country: "hk"),
        AccountBrandStyle(key: "brand:octopus", label: "Octopus", shortText: "八", bgColor: Color(red: 0.96, green: 0.48, blue: 0.12), textColor: .white, appStoreId: "1114430602", country: "hk"),
        AccountBrandStyle(key: "brand:payme", label: "PayMe", shortText: "PayMe", bgColor: Color(red: 0.86, green: 0.12, blue: 0.25), textColor: .white, appStoreId: "1184264977", country: "hk"),
        AccountBrandStyle(key: "brand:alipayhk", label: "AlipayHK", shortText: "支", bgColor: Color(red: 0.09, green: 0.47, blue: 1.0), textColor: .white, appStoreId: "1210638245", country: "hk"),
        AccountBrandStyle(key: "brand:bochk", label: "BOCHK", shortText: "中銀", bgColor: Color(red: 0.65, green: 0.07, blue: 0.18), textColor: .white, appStoreId: "1534534188", country: "hk"),
        AccountBrandStyle(key: "brand:hangseng", label: "Hang Seng", shortText: "恒生", bgColor: Color(red: 0.0, green: 0.45, blue: 0.30), textColor: .white, appStoreId: "1039256353", country: "hk"),
        AccountBrandStyle(key: "brand:mox", label: "Mox", shortText: "Mox", bgColor: Color(red: 0.05, green: 0.16, blue: 0.36), textColor: Color(red: 0.25, green: 0.85, blue: 0.85), appStoreId: "1505743481", country: "hk"),
        AccountBrandStyle(key: "brand:zabank", label: "ZA Bank", shortText: "ZA", bgColor: Color(red: 0.08, green: 0.72, blue: 0.42), textColor: .white, appStoreId: "1477150600", country: "hk"),
        AccountBrandStyle(key: "brand:wechatpay", label: "WeChat Pay", shortText: "微", bgColor: Color(red: 0.04, green: 0.75, blue: 0.37), textColor: .white, appStoreId: "414478124", country: "hk"),
        AccountBrandStyle(key: "brand:commbank", label: "CommBank", shortText: "CBA", bgColor: Color(red: 1.0, green: 0.80, blue: 0.0), textColor: .black, appStoreId: "310251202", country: "au"),
        AccountBrandStyle(key: "brand:applepay", label: "Apple Pay", shortText: "Pay", bgColor: Color.black, textColor: .white, appStoreId: nil, country: "hk")
    ]
    
    static func match(_ key: String) -> AccountBrandStyle? {
        all.first(where: { $0.key == key })
    }
}

#if os(iOS)
@MainActor
final class BrandIconLoader: ObservableObject {
    static let shared = BrandIconLoader()
    
    @Published private(set) var images: [String: UIImage] = [:]
    private var loadingKeys: Set<String> = []
    
    private struct ITunesLookupResponse: Decodable {
        let results: [ITunesAppResult]
    }
    private struct ITunesAppResult: Decodable {
        let artworkUrl512: String?
        let artworkUrl100: String?
    }
    
    private func cacheURL(for key: String) -> URL? {
        let safeName = key.replacingOccurrences(of: ":", with: "_")
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("brand_\(safeName).png")
    }
    
    func image(for brand: AccountBrandStyle) -> UIImage? {
        // 1. Check in-memory cache
        if let mem = images[brand.key] { return mem }
        // 2. Check optional local Xcode Assets (e.g. icon_hsbc)
        if let bundled = UIImage(named: brand.assetName) { return bundled }
        // 3. Check local disk cache (instant offline load, no @Published mutation during render)
        if let url = cacheURL(for: brand.key),
           let data = try? Data(contentsOf: url),
           let diskImg = UIImage(data: data) {
            return diskImg
        }
        return nil
    }
    
    func loadIfNeeded(for brand: AccountBrandStyle) {
        guard let appId = brand.appStoreId else { return }
        if image(for: brand) != nil || loadingKeys.contains(brand.key) { return }
        
        loadingKeys.insert(brand.key)
        Task {
            defer { loadingKeys.remove(brand.key) }
            guard let lookupURL = URL(string: "https://itunes.apple.com/lookup?id=\(appId)&country=\(brand.country)") else { return }
            do {
                let (jsonData, _) = try await URLSession.shared.data(from: lookupURL)
                let decoded = try JSONDecoder().decode(ITunesLookupResponse.self, from: jsonData)
                guard let urlStr = decoded.results.first?.artworkUrl512 ?? decoded.results.first?.artworkUrl100,
                      let imgURL = URL(string: urlStr) else { return }
                
                let (imgData, _) = try await URLSession.shared.data(from: imgURL)
                if let downloaded = UIImage(data: imgData) {
                    if let saveURL = cacheURL(for: brand.key) {
                        try? imgData.write(to: saveURL, options: .atomic)
                    }
                    self.images[brand.key] = downloaded
                }
            } catch {
                // Keep fallback badge if offline
            }
        }
    }
}
#endif

struct AccountIconView: View {
    let icon: String
    var size: CGFloat = 28
    #if os(iOS)
    @ObservedObject private var loader = BrandIconLoader.shared
    #endif
    
    var body: some View {
        if icon.hasPrefix("emoji:") {
            let emoji = String(icon.dropFirst(6))
            Text(emoji.isEmpty ? "💳" : emoji)
                .font(.system(size: size * 0.72))
                .frame(width: size, height: size)
        } else if let brand = AccountBrandStyle.match(icon) {
            #if os(iOS)
            Group {
                if let uiImage = loader.image(for: brand) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                                .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
                        )
                } else {
                    fallbackBadge(for: brand)
                }
            }
            .onAppear {
                loader.loadIfNeeded(for: brand)
            }
            #else
            fallbackBadge(for: brand)
            #endif
        } else {
            Image(systemName: icon)
                .font(.system(size: size * 0.62, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: size, height: size)
        }
    }
    
    @ViewBuilder
    private func fallbackBadge(for brand: AccountBrandStyle) -> some View {
        Text(brand.shortText)
            .font(.system(size: brand.shortText.count > 2 ? size * 0.28 : size * 0.42, weight: .heavy, design: .rounded))
            .foregroundStyle(brand.textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: size, height: size)
            .background(brand.bgColor)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }
}


struct AccountIconPickerSection: View {
    @EnvironmentObject var store: BudgetStore
    @Binding var selectedIcon: String
    
    @State private var pickerTab = 0 // 0 = Brands, 1 = Emoji, 2 = SF Symbols
    @State private var customEmoji = ""
    
    let quickEmojis = [
        "🏦", "💳", "💵", "👛", "🐙", "📱",
        "💰", "🪙", "🦘", "✈️", "🛍️", "🏠",
        "📈", "🎁", "💎", "🧧"
    ]
    
    let sfSymbols = [
        "building.columns.fill", "building.columns", "creditcard.fill", "wallet.pass.fill",
        "banknote.fill", "wave.3.right.circle.fill", "qrcode", "dollarsign.circle.fill",
        "yensign.circle.fill", "sterlingsign.circle.fill", "eurosign.circle.fill", "iphone",
        "applelogo", "briefcase.fill", "chart.line.uptrend.xyaxis", "bag.fill",
        "airplane", "house.fill", "tram.fill", "lock.shield.fill"
    ]
    
    var body: some View {
        Section(store.t("Icon", "圖示")) {
            // Live Preview
            HStack {
                Spacer()
                AccountIconView(icon: selectedIcon, size: 52)
                Spacer()
            }
            .padding(.vertical, 4)
            
            Picker("", selection: $pickerTab) {
                Text(store.t("Banks", "銀行／錢包")).tag(0)
                Text(store.t("Emoji", "表情符號")).tag(1)
                Text(store.t("Symbols", "系統圖示")).tag(2)
            }
            .pickerStyle(.segmented)
            
            if pickerTab == 0 {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12) {
                    ForEach(AccountBrandStyle.all, id: \.key) { brand in
                        VStack(spacing: 4) {
                            AccountIconView(icon: brand.key, size: 40)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(selectedIcon == brand.key ? Color.accentColor : Color.clear, lineWidth: 2.5)
                                        .padding(-3)
                                )
                            Text(brand.label)
                                .font(.caption2)
                                .lineLimit(1)
                                .foregroundStyle(.secondary)
                        }
                        .onTapGesture { selectedIcon = brand.key }
                    }
                }
                .padding(.vertical, 6)
            } else if pickerTab == 1 {
                HStack {
                    Text(store.t("Custom Emoji", "自訂 Emoji"))
                    Spacer()
                    TextField("🐙", text: $customEmoji)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        .onChange(of: customEmoji) { _, newValue in
                            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if let firstChar = trimmed.first {
                                let single = String(firstChar)
                                if customEmoji != single { customEmoji = single }
                                selectedIcon = "emoji:\(single)"
                            }
                        }
                }
                
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 10) {
                    ForEach(quickEmojis, id: \.self) { em in
                        let key = "emoji:\(em)"
                        Text(em)
                            .font(.title2)
                            .frame(width: 42, height: 42)
                            .background(selectedIcon == key ? Color.accentColor.opacity(0.22) : Color.clear)
                            .clipShape(Circle())
                            .onTapGesture {
                                customEmoji = em
                                selectedIcon = key
                            }
                    }
                }
                .padding(.vertical, 4)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 10) {
                    ForEach(sfSymbols, id: \.self) { ic in
                        Image(systemName: ic)
                            .font(.title3)
                            .frame(width: 42, height: 42)
                            .foregroundStyle(selectedIcon == ic ? Color.accentColor : Color.primary)
                            .background(selectedIcon == ic ? Color.accentColor.opacity(0.2) : Color.clear)
                            .clipShape(Circle())
                            .onTapGesture { selectedIcon = ic }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .onAppear {
            if selectedIcon.hasPrefix("brand:") {
                pickerTab = 0
            } else if selectedIcon.hasPrefix("emoji:") {
                pickerTab = 1
                customEmoji = String(selectedIcon.dropFirst(6))
            } else {
                pickerTab = 2
            }
        }
    }
}
// MARK: - Cross-Platform UI Helpers
extension Color {
    static var appBackground: Color {
        #if os(iOS)
        return Color(UIColor.systemBackground)
        #else
        return Color.clear
        #endif
    }
    
    static var cardBackground: Color {
        #if os(iOS)
        return Color(UIColor.secondarySystemBackground)
        #else
        return Color.gray.opacity(0.12)
        #endif
    }
    
    static var pillBackground: Color {
        #if os(iOS)
        return Color(UIColor.secondarySystemFill)
        #else
        return Color.gray.opacity(0.2)
        #endif
    }
    
    static var keyBackground: Color {
        #if os(iOS)
        return Color(UIColor.tertiarySystemFill)
        #else
        return Color.gray.opacity(0.15)
        #endif
    }
}

#if os(iOS)
private struct DecimalPadDoneModifier: ViewModifier {
    @FocusState private var isFocused: Bool
    
    func body(content: Content) -> some View {
        content
            .keyboardType(.decimalPad)
            .focused($isFocused)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    if isFocused {
                        Spacer()
                        Button(BudgetStore.shared.t("Done", "完成")) {
                            isFocused = false
                        }
                        .bold()
                    }
                }
            }
    }
}
#endif

extension View {
    @ViewBuilder
    func iOSDecimalPad() -> some View {
        #if os(iOS)
        self.modifier(DecimalPadDoneModifier())
        #else
        self
        #endif
    }
    
    @ViewBuilder
    func iOSInlineTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
    
    func undoToastHost(store: BudgetStore) -> some View {
        self.safeAreaInset(edge: .bottom, spacing: 0) {
            if let banner = store.activeUndoBanner {
                HStack(spacing: 10) {
                    Image(systemName: "trash.slash.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.9))
                    Text(banner.message)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.performUndo()
                        }
                    } label: {
                        Text(store.t("Undo", "復原"))
                            .font(.subheadline.bold())
                            .foregroundStyle(.yellow)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.dismissUndoBanner()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(red: 0.14, green: 0.14, blue: 0.16).opacity(0.96))
                        .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
                )
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: store.activeUndoBanner?.id)
    }
}

