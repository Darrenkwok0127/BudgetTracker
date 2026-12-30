import SwiftUI

// MARK: - Recurring Payments Management View
struct RecurringPaymentsView: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) private var dismiss
    var showDoneButton: Bool = false
    
    @State private var showAddSheet = false
    @State private var editingRule: RecurringPayment? = nil
    
    private var ledgerRules: [RecurringPayment] {
        store.activeLedgerRecurringPayments
    }
    
    private var activeRules: [RecurringPayment] {
        ledgerRules.filter { $0.isActive }
    }
    
    private var inactiveRules: [RecurringPayment] {
        ledgerRules.filter { !$0.isActive }
    }
    
    private var estimates: (expense: Double, income: Double) {
        store.monthlyRecurringEstimates()
    }
    
    var body: some View {
        List {
            if !activeRules.isEmpty {
                Section {
                    HStack {
                        SummaryMetric(
                            title: store.t("Est. Monthly Income", "每月預計收入"),
                            amountText: "+\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(estimates.income))",
                            color: .green
                        )
                        Divider().frame(height: 32)
                        SummaryMetric(
                            title: store.t("Est. Monthly Expense", "每月預計支出"),
                            amountText: "-\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(estimates.expense))",
                            color: .red
                        )
                        Divider().frame(height: 32)
                        let net = estimates.income - estimates.expense
                        SummaryMetric(
                            title: store.t("Est. Net", "預計淨額"),
                            amountText: "\(net >= 0 ? "+" : "-")\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(abs(net)))",
                            color: net >= 0 ? .primary : .red
                        )
                    }
                    .padding(.vertical, 4)
                }
            }
            
            if ledgerRules.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(store.t("No Recurring Payments", "暫無定期收支"), systemImage: "repeat.circle")
                    } description: {
                        Text(store.t(
                            "Automate subscriptions, rent, bills, transfers, or salary on a schedule.",
                            "設定訂閱、租金、帳單、轉帳或薪金，按週期自動記錄。"
                        ))
                    } actions: {
                        Button {
                            showAddSheet = true
                        } label: {
                            Text(store.t("Add Recurring Payment", "新增定期收支"))
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 24)
                }
                .listRowBackground(Color.clear)
            } else {
                if !activeRules.isEmpty {
                    Section(store.t("Active (\(activeRules.count))", "進行中 (\(activeRules.count))")) {
                        ForEach(activeRules) { rule in
                            Button {
                                editingRule = rule
                            } label: {
                                RecurringPaymentRow(rule: rule)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    store.deleteRecurringPayment(rule)
                                } label: {
                                    Label(store.t("Delete", "刪除"), systemImage: "trash")
                                }
                                
                                Button {
                                    store.toggleRecurringPaymentActive(rule)
                                } label: {
                                    Label(store.t("Pause", "暫停"), systemImage: "pause.circle.fill")
                                }
                                .tint(.gray)
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    store.triggerRecurringPaymentNow(rule)
                                } label: {
                                    Label(store.t("Record Now", "立即入帳"), systemImage: "checkmark.circle.fill")
                                }
                                .tint(.green)
                                
                                Button {
                                    store.skipNextOccurrence(for: rule)
                                } label: {
                                    Label(store.t("Skip Next", "略過下期"), systemImage: "forward.end.fill")
                                }
                                .tint(.orange)
                            }
                            .contextMenu {
                                Button {
                                    editingRule = rule
                                } label: {
                                    Label(store.t("Edit", "編輯"), systemImage: "pencil")
                                }
                                Button {
                                    store.triggerRecurringPaymentNow(rule)
                                } label: {
                                    Label(store.t("Record Upcoming Now", "立即入帳本期"), systemImage: "checkmark.circle")
                                }
                                Button {
                                    store.skipNextOccurrence(for: rule)
                                } label: {
                                    Label(store.t("Skip Next Occurrence", "略過下一次"), systemImage: "forward.end")
                                }
                                Button {
                                    store.toggleRecurringPaymentActive(rule)
                                } label: {
                                    Label(store.t("Pause", "暫停"), systemImage: "pause.circle")
                                }
                                Divider()
                                Button(role: .destructive) {
                                    store.deleteRecurringPayment(rule)
                                } label: {
                                    Label(store.t("Delete", "刪除"), systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                
                if !inactiveRules.isEmpty {
                    Section(store.t("Paused / Ended (\(inactiveRules.count))", "已暫停／已結束 (\(inactiveRules.count))")) {
                        ForEach(inactiveRules) { rule in
                            Button {
                                editingRule = rule
                            } label: {
                                RecurringPaymentRow(rule: rule)
                                    .opacity(0.6)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    store.deleteRecurringPayment(rule)
                                } label: {
                                    Label(store.t("Delete", "刪除"), systemImage: "trash")
                                }
                                
                                Button {
                                    store.toggleRecurringPaymentActive(rule)
                                } label: {
                                    Label(store.t("Resume", "恢復"), systemImage: "play.circle.fill")
                                }
                                .tint(.accentColor)
                            }
                            .contextMenu {
                                Button {
                                    editingRule = rule
                                } label: {
                                    Label(store.t("Edit", "編輯"), systemImage: "pencil")
                                }
                                Button {
                                    store.toggleRecurringPaymentActive(rule)
                                } label: {
                                    Label(store.t("Resume", "恢復啟用"), systemImage: "play.circle")
                                }
                                Divider()
                                Button(role: .destructive) {
                                    store.deleteRecurringPayment(rule)
                                } label: {
                                    Label(store.t("Delete", "刪除"), systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(store.t("Recurring Payments", "定期收支"))
        .iOSInlineTitle()
        .toolbar {
            if showDoneButton {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Done", "完成")) { dismiss() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddEditRecurringPaymentSheet()
        }
        .sheet(item: $editingRule) { rule in
            AddEditRecurringPaymentSheet(editingRule: rule)
        }
    }
}

// MARK: - Recurring Payment List Row
struct RecurringPaymentRow: View {
    @EnvironmentObject var store: BudgetStore
    let rule: RecurringPayment
    
    private var displayTitle: String {
        let trimmed = rule.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if rule.type == .transfer {
            return "\(store.accountName(for: rule.accountId)) → \(store.accountName(for: rule.toAccountId))"
        }
        return rule.subcategoryName != nil ? "\(rule.categoryName) • \(rule.subcategoryName!)" : rule.categoryName
    }
    
    private var tintColor: Color {
        switch rule.type {
        case .expense: return .red
        case .income: return .green
        case .transfer: return .blue
        }
    }
    
    private var signPrefix: String {
        switch rule.type {
        case .expense: return "-"
        case .income: return "+"
        case .transfer: return "⇄"
        }
    }
    
    private var isAccountMissing: Bool {
        let missingFrom = !store.accounts.contains(where: { $0.id == rule.accountId })
        let missingTo = rule.type == .transfer && !store.accounts.contains(where: { $0.id == rule.toAccountId })
        return missingFrom || missingTo
    }
    
    private var nextDueText: String {
        let cal = Calendar.current
        if !rule.isActive {
            if let end = rule.endDate, cal.startOfDay(for: rule.nextDueDate) > cal.startOfDay(for: end) {
                return store.t("Completed", "已完成")
            }
            return store.t("Paused", "已暫停")
        }
        if cal.startOfDay(for: rule.nextDueDate) < cal.startOfDay(for: Date()) {
            return store.t("Overdue: ", "已逾期：") + rule.nextDueDate.formatted(date: .abbreviated, time: .omitted)
        }
        if cal.isDateInToday(rule.nextDueDate) {
            return store.t("Due today", "今日到期")
        }
        if cal.isDateInTomorrow(rule.nextDueDate) {
            return store.t("Due tomorrow", "明日到期")
        }
        return store.t("Next: ", "下次：") + rule.nextDueDate.formatted(date: .abbreviated, time: .omitted)
    }
    
    private var nextDueColor: Color {
        guard rule.isActive else { return .secondary }
        let cal = Calendar.current
        let dueStart = cal.startOfDay(for: rule.nextDueDate)
        let todayStart = cal.startOfDay(for: Date())
        if dueStart < todayStart { return .red }
        if dueStart == todayStart { return .orange }
        return .secondary
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: rule.type == .transfer ? "arrow.left.arrow.right" : rule.categoryIcon)
                .font(.title3)
                .foregroundStyle(tintColor)
                .frame(width: 34, height: 34)
                .background(tintColor.opacity(0.14))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(displayTitle)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    
                    Text(rule.frequency.localizedTitle(store.language))
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14))
                        .foregroundStyle(Color.accentColor)
                        .clipShape(Capsule())
                    
                    if !rule.autoPost {
                        Text(store.t("Confirm", "待確認"))
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.18))
                            .foregroundStyle(.orange)
                            .clipShape(Capsule())
                    }
                }
                
                HStack(spacing: 5) {
                    if rule.type == .transfer {
                        Text("\(store.accountName(for: rule.accountId)) → \(store.accountName(for: rule.toAccountId))")
                    } else {
                        Text("\(rule.categoryName) • \(store.accountName(for: rule.accountId))")
                    }
                    Text("•")
                    Text(nextDueText)
                        .foregroundStyle(nextDueColor)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                
                if isAccountMissing {
                    Label(store.t("Account missing — tap to update", "帳戶已不存在 — 點擊重新選擇"), systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }
            
            Spacer()
            
            let cur = store.currencySymbol(for: store.accountCurrency(for: rule.accountId))
            Text("\(signPrefix)\(cur)\(store.formatExactDecimal(rule.amount))")
                .font(.subheadline.bold())
                .foregroundStyle(tintColor)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Add / Edit Recurring Payment Sheet
struct AddEditRecurringPaymentSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) private var dismiss
    
    let editingRule: RecurringPayment?
    
    @State private var title: String
    @State private var type: TransactionType
    @State private var amountText: String
    @State private var selectedCategoryName: String
    @State private var selectedCategoryIcon: String
    @State private var selectedSubcategory: String
    @State private var accountId: UUID
    @State private var toAccountId: UUID?
    @State private var frequency: RecurringFrequency
    @State private var scheduleDate: Date
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var autoPost: Bool
    @State private var isActive: Bool
    @State private var note: String
    @State private var showDeleteConfirm = false
    
    init(editingRule: RecurringPayment? = nil, seedTransaction: TransactionRecord? = nil) {
        self.editingRule = editingRule
        let store = BudgetStore.shared
        let firstAccountId = store.accounts.first?.id ?? UUID()
        let secondAccountId = store.accounts.dropFirst().first?.id
        
        if let rule = editingRule {
            let matchedCat = store.categories.first(where: {
                $0.type == rule.type && ($0.nameEN == rule.categoryName || $0.nameZH == rule.categoryName)
            })
            _title = State(initialValue: rule.title)
            _type = State(initialValue: rule.type)
            _amountText = State(initialValue: store.formatExactDecimal(rule.amount))
            _selectedCategoryName = State(initialValue: matchedCat?.localizedName(store.language) ?? rule.categoryName)
            _selectedCategoryIcon = State(initialValue: matchedCat?.icon ?? rule.categoryIcon)
            _selectedSubcategory = State(initialValue: rule.subcategoryName ?? "")
            _accountId = State(initialValue: store.accounts.contains(where: { $0.id == rule.accountId }) ? rule.accountId : firstAccountId)
            _toAccountId = State(initialValue: rule.toAccountId ?? secondAccountId)
            _frequency = State(initialValue: rule.frequency)
            _scheduleDate = State(initialValue: rule.nextDueDate)
            _hasEndDate = State(initialValue: rule.endDate != nil)
            _endDate = State(initialValue: rule.endDate ?? Calendar.current.date(byAdding: .year, value: 1, to: rule.nextDueDate) ?? rule.nextDueDate)
            _autoPost = State(initialValue: rule.autoPost)
            _isActive = State(initialValue: rule.isActive)
            _note = State(initialValue: rule.note)
        } else if let tx = seedTransaction {
            let nextCycle = RecurringFrequency.monthly.nextDate(from: tx.date, occurrenceIndex: 1)
            let matchedCat = store.categories.first(where: {
                $0.type == tx.type && ($0.nameEN == tx.categoryName || $0.nameZH == tx.categoryName)
            })
            _title = State(initialValue: tx.note.isEmpty ? tx.categoryName : tx.note)
            _type = State(initialValue: tx.type)
            _amountText = State(initialValue: store.formatExactDecimal(tx.amount))
            _selectedCategoryName = State(initialValue: matchedCat?.localizedName(store.language) ?? tx.categoryName)
            _selectedCategoryIcon = State(initialValue: matchedCat?.icon ?? tx.categoryIcon)
            _selectedSubcategory = State(initialValue: tx.subcategoryName ?? "")
            _accountId = State(initialValue: store.accounts.contains(where: { $0.id == tx.accountId }) ? tx.accountId : firstAccountId)
            _toAccountId = State(initialValue: tx.toAccountId ?? store.accounts.first(where: { $0.id != tx.accountId })?.id)
            _frequency = State(initialValue: .monthly)
            _scheduleDate = State(initialValue: nextCycle)
            _hasEndDate = State(initialValue: false)
            _endDate = State(initialValue: Calendar.current.date(byAdding: .year, value: 1, to: nextCycle) ?? nextCycle)
            _autoPost = State(initialValue: true)
            _isActive = State(initialValue: true)
            _note = State(initialValue: tx.note)
        } else {
            let defaultCat = store.categories.first(where: { $0.type == .expense })
            let today = Date()
            _title = State(initialValue: "")
            _type = State(initialValue: .expense)
            _amountText = State(initialValue: "")
            _selectedCategoryName = State(initialValue: defaultCat?.localizedName(store.language) ?? "Bills")
            _selectedCategoryIcon = State(initialValue: defaultCat?.icon ?? "bolt.fill")
            _selectedSubcategory = State(initialValue: "")
            _accountId = State(initialValue: firstAccountId)
            _toAccountId = State(initialValue: secondAccountId)
            _frequency = State(initialValue: .monthly)
            _scheduleDate = State(initialValue: today)
            _hasEndDate = State(initialValue: false)
            _endDate = State(initialValue: Calendar.current.date(byAdding: .year, value: 1, to: today) ?? today)
            _autoPost = State(initialValue: true)
            _isActive = State(initialValue: true)
            _note = State(initialValue: "")
        }
    }
    
    private var matchingCategories: [CategoryItem] {
        store.categories.filter { $0.type == type }
    }
    
    private var activeCategory: CategoryItem? {
        matchingCategories.first(where: {
            $0.nameEN == selectedCategoryName || $0.nameZH == selectedCategoryName
        })
    }
    
    private var parsedAmount: Double {
        Double(amountText) ?? 0
    }
    
    private var isValid: Bool {
        guard !store.accounts.isEmpty, parsedAmount > 0 else { return false }
        if type == .transfer {
            return toAccountId != nil && toAccountId != accountId
        }
        return true
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Payment Details", "收支內容")) {
                    TextField(store.t("Title (e.g. Netflix, Rent, Salary)", "名稱（例如：Netflix、租金、薪金）"), text: $title)
                    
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
                
                Section {
                    Picker(store.t("Frequency", "重複週期"), selection: $frequency) {
                        ForEach(RecurringFrequency.allCases, id: \.self) { freq in
                            Text(freq.localizedTitle(store.language)).tag(freq)
                        }
                    }
                    
                    DatePicker(
                        editingRule == nil ? store.t("Start Date", "開始日期") : store.t("Next Due Date", "下次到期日"),
                        selection: $scheduleDate,
                        displayedComponents: [.date]
                    )
                    .onChange(of: scheduleDate) { _, newDate in
                        if endDate < newDate {
                            endDate = newDate
                        }
                    }
                    
                    Toggle(store.t("Set End Date", "設定結束日期"), isOn: $hasEndDate)
                    
                    if hasEndDate {
                        DatePicker(
                            store.t("End Date", "結束日期"),
                            selection: $endDate,
                            in: scheduleDate...,
                            displayedComponents: [.date]
                        )
                    }
                } header: {
                    Text(store.t("Schedule", "週期設定"))
                } footer: {
                    if Calendar.current.startOfDay(for: scheduleDate) <= Calendar.current.startOfDay(for: Date()) && isActive {
                        Text(autoPost
                             ? store.t("This date is today or earlier, so the due occurrence will be recorded immediately upon saving.", "此日期為今天或以前，儲存後將立即入帳。")
                             : store.t("This date is today or earlier, so the due occurrence will be added to Pending Transactions upon saving.", "此日期為今天或以前，儲存後將立即加入主頁「待確認交易」。"))
                    }
                }
                
                Section {
                    Toggle(store.t("Auto-Record Immediately", "到期自動直接入帳"), isOn: $autoPost)
                    if editingRule != nil {
                        Toggle(store.t("Active", "啟用中"), isOn: $isActive)
                    }
                    TextField(store.t("Note (Optional)", "備註（選填）"), text: $note)
                } header: {
                    Text(store.t("Automation & Note", "自動化與備註"))
                } footer: {
                    Text(autoPost
                         ? store.t("Automatically adds to Transactions and updates account balance on each due date.", "每次到期時自動記錄到收支明細並更新帳戶餘額。")
                         : store.t("Adds to the Main Menu Pending Area with a notification so you can confirm before updating your balance.", "每次到期時先放入主頁「待確認交易」區並發送通知，確認後才更新餘額。"))
                }
                
                if editingRule != nil {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label(store.t("Delete Recurring Payment", "刪除此定期收支"), systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(editingRule == nil ? store.t("New Recurring Payment", "新增定期收支") : store.t("Edit Recurring Payment", "編輯定期收支"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        saveRule()
                    }
                    .disabled(!isValid)
                }
            }
            .alert(store.t("Delete this recurring payment?", "確定刪除此定期收支？"), isPresented: $showDeleteConfirm) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Delete", "刪除"), role: .destructive) {
                    if let rule = editingRule {
                        store.deleteRecurringPayment(rule)
                    }
                    dismiss()
                }
            }
        }
    }
    
    private func saveRule() {
        guard isValid else { return }
        let resolvedCategoryName = (type == .transfer) ? store.t("Transfer", "轉帳") : selectedCategoryName
        let resolvedCategoryIcon = (type == .transfer) ? "arrow.left.arrow.right" : selectedCategoryIcon
        let resolvedSubcategory = (type == .transfer || selectedSubcategory.isEmpty) ? nil : selectedSubcategory
        let resolvedToAccount = (type == .transfer) ? toAccountId : nil
        let resolvedEndDate = hasEndDate ? endDate : nil
        
        if var existing = editingRule {
            let cal = Calendar.current
            let dateChanged = !cal.isDate(existing.nextDueDate, inSameDayAs: scheduleDate)
            let freqChanged = existing.frequency != frequency
            
            existing.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.type = type
            existing.amount = parsedAmount
            existing.categoryName = resolvedCategoryName
            existing.subcategoryName = resolvedSubcategory
            existing.categoryIcon = resolvedCategoryIcon
            existing.accountId = accountId
            existing.toAccountId = resolvedToAccount
            existing.note = note
            existing.frequency = frequency
            existing.endDate = resolvedEndDate
            existing.autoPost = autoPost
            existing.isActive = isActive
            
            if dateChanged || freqChanged {
                existing.startDate = scheduleDate
                existing.nextDueDate = scheduleDate
                existing.occurrenceIndex = 0
            }
            
            store.updateRecurringPayment(existing)
        } else {
            let newRule = RecurringPayment(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                type: type,
                amount: parsedAmount,
                categoryName: resolvedCategoryName,
                subcategoryName: resolvedSubcategory,
                categoryIcon: resolvedCategoryIcon,
                accountId: accountId,
                toAccountId: resolvedToAccount,
                ledgerId: store.activeLedgerId,
                note: note,
                frequency: frequency,
                startDate: scheduleDate,
                nextDueDate: scheduleDate,
                endDate: resolvedEndDate,
                occurrenceIndex: 0,
                isActive: true,
                autoPost: autoPost
            )
            store.addRecurringPayment(newRule)
        }
        dismiss()
    }
}
