import SwiftUI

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

// MARK: - TAB 1: Main Menu (Expense & Income Interactive Icon Groups)
struct MainMenuView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var selectedCategory: CategoryItem?
    @State private var showAddCategory = false
    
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
                VStack(alignment: .leading, spacing: 24) {
                    // Expense Group
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.t("Expense", "支出"), systemImage: "arrow.down.circle.fill")
                            .font(.title3.bold())
                            .foregroundStyle(.red)
                        
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(expenseCategories) { item in
                                CategoryIconButton(item: item, color: .red) {
                                    selectedCategory = item
                                }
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
                                CategoryIconButton(item: item, color: .green) {
                                    selectedCategory = item
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color.cardBackground)
                    .cornerRadius(16)
                }
                .padding()
            }
            .navigationTitle(store.t("Quick Record", "快速記帳"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddCategory = true
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                }
            }
            .sheet(item: $selectedCategory) { category in
                AddTransactionSheet(category: category)
            }
            .sheet(isPresented: $showAddCategory) {
                AddCategorySheet()
            }
        }
    }
}

struct CategoryIconButton: View {
    @EnvironmentObject var store: BudgetStore
    let item: CategoryItem
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: item.icon)
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .background(color.opacity(0.15))
                    .foregroundStyle(color)
                    .clipShape(Circle())
                
                Text(item.localizedName(store.language))
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(Color.primary)
            }
        }
        .buttonStyle(.plain)
    }
}

struct AddTransactionSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    let category: CategoryItem
    
    @State private var amountText = ""
    @State private var selectedAccountId: UUID?
    @State private var note = ""
    @State private var date = Date()
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Amount", "金額")) {
                    HStack {
                        Text(store.currency).bold()
                        TextField("0.00", text: $amountText)
                            .iOSDecimalPad()
                            .font(.title2.bold())
                    }
                }
                
                Section(store.t("Details", "詳細資料")) {
                    Picker(store.t("Account", "帳戶"), selection: $selectedAccountId) {
                        ForEach(store.accounts) { acc in
                            Text(acc.name).tag(Optional(acc.id))
                        }
                    }
                    DatePicker(store.t("Date", "日期"), selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField(store.t("Note (Optional)", "備註（選填）"), text: $note)
                }
            }
            .navigationTitle(category.localizedName(store.language))
            .iOSInlineTitle()
            .onAppear { selectedAccountId = store.accounts.first?.id }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        if let val = Double(amountText), let accId = selectedAccountId {
                            store.addTransaction(
                                type: category.type,
                                amount: val,
                                categoryName: category.localizedName(store.language),
                                categoryIcon: category.icon,
                                accountId: accId,
                                note: note,
                                date: date
                            )
                            dismiss()
                        }
                    }
                    .disabled(Double(amountText) == nil || selectedAccountId == nil)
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
                
                Section(store.t("Choose Icon", "選擇圖示")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 12) {
                        ForEach(availableIcons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(selectedIcon == icon ? Color.accentColor.opacity(0.25) : Color.clear)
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
                        store.addCategory(nameEN: nameEN, nameZH: nameZH, icon: selectedIcon, type: type)
                        dismiss()
                    }
                    .disabled(nameEN.isEmpty && nameZH.isEmpty)
                }
            }
        }
    }
}

// MARK: - TAB 2: Account Menu (Centered Net Worth & Transfer)
struct AccountsView: View {
    @EnvironmentObject var store: BudgetStore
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
                        
                        Text("\(store.currency) \(store.netWorth, specifier: "%.2f")")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(store.netWorth >= 0 ? Color.primary : Color.red)
                        
                        Button {
                            showTransfer = true
                        } label: {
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
                
                // Account List
                Section(store.t("My Accounts", "我的帳戶")) {
                    ForEach(store.accounts) { acc in
                        HStack {
                            Image(systemName: acc.icon)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 30)
                            Text(acc.name)
                                .font(.body.weight(.medium))
                            Spacer()
                            Text("\(store.currency) \(acc.balance, specifier: "%.2f")")
                                .bold()
                                .foregroundStyle(acc.balance >= 0 ? Color.primary : Color.red)
                        }
                    }
                }
            }
            .navigationTitle(store.t("Accounts", "帳戶"))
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
                        Text(acc.name).tag(Optional(acc.id))
                    }
                }
                Picker(store.t("To Account", "轉入帳戶"), selection: $toAccountId) {
                    ForEach(store.accounts) { acc in
                        Text(acc.name).tag(Optional(acc.id))
                    }
                }
                HStack {
                    Text(store.currency).bold()
                    TextField("0.00", text: $amountText)
                        .iOSDecimalPad()
                }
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
    @State private var icon = "building.columns.fill"
    let icons = ["building.columns.fill", "creditcard.fill", "wallet.pass.fill", "qrcode", "banknote.fill"]
    
    var body: some View {
        NavigationStack {
            Form {
                TextField(store.t("Account Name", "帳戶名稱"), text: $name)
                TextField(store.t("Initial Balance", "初始餘額"), text: $balanceText)
                    .iOSDecimalPad()
                Picker(store.t("Icon", "圖示"), selection: $icon) {
                    ForEach(icons, id: \.self) { ic in
                        Label(ic, systemImage: ic).tag(ic)
                    }
                }
            }
            .navigationTitle(store.t("New Account", "新增帳戶"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        store.addAccount(name: name, icon: icon, initialBalance: Double(balanceText) ?? 0)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}

// MARK: - TAB 3: Transactions Menu (Color-Coded Calendar + Summary + Full List)
struct TransactionsView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var currentMonth = Date()
    private let calendar = Calendar.current
    
    var monthTransactions: [TransactionRecord] {
        store.transactions.filter { calendar.isDate($0.date, equalTo: currentMonth, toGranularity: .month) }
    }
    
    var monthIncome: Double {
        monthTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
    }
    
    var monthExpense: Double {
        monthTransactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Month Switcher
                HStack {
                    Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(monthYearString(currentMonth)).font(.headline)
                    Spacer()
                    Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                
                // Calendar Grid
                CalendarMonthGrid(month: currentMonth, transactions: monthTransactions)
                    .padding(.horizontal, 8)
                
                // Bottom of Calendar: Income | Expense | Balance
                HStack {
                    SummaryMetric(title: store.t("Income", "收入"), amount: monthIncome, color: .green, currency: store.currency)
                    Divider().frame(height: 32)
                    SummaryMetric(title: store.t("Expense", "支出"), amount: monthExpense, color: .red, currency: store.currency)
                    Divider().frame(height: 32)
                    SummaryMetric(title: store.t("Balance", "結餘"), amount: monthIncome - monthExpense, color: .primary, currency: store.currency)
                }
                .padding(.vertical, 10)
                .background(Color.cardBackground)
                
                // Full List of All Records (Expense, Income, Transfer)
                List {
                    ForEach(monthTransactions) { tx in
                        HStack {
                            Image(systemName: tx.categoryIcon)
                                .foregroundStyle(colorFor(tx.type))
                                .frame(width: 28)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.type == .transfer
                                     ? "\(store.accountName(for: tx.accountId)) → \(store.accountName(for: tx.toAccountId))"
                                     : tx.categoryName)
                                    .font(.body.weight(.medium))
                                
                                HStack(spacing: 6) {
                                    Text(tx.date.formatted(date: .abbreviated, time: .shortened))
                                    if !tx.note.isEmpty { Text("• \(tx.note)") }
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            
                            Spacer()
                            
                            Text("\(tx.type == .expense ? "-" : (tx.type == .income ? "+" : ""))\(tx.amount, specifier: "%.2f")")
                                .bold()
                                .foregroundStyle(colorFor(tx.type))
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            store.deleteTransaction(monthTransactions[idx])
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle(store.t("Transactions", "收支明細"))
            .iOSInlineTitle()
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
        }
    }
    
    func monthYearString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = store.language == .english ? "MMMM yyyy" : "yyyy年 M月"
        return df.string(from: date)
    }
}

struct SummaryMetric: View {
    let title: String
    let amount: Double
    let color: Color
    let currency: String
    
    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text("\(amount, specifier: "%.0f")")
                .font(.subheadline.bold())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
}

struct CalendarMonthGrid: View {
    let month: Date
    let transactions: [TransactionRecord]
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
                        
                        VStack(spacing: 1) {
                            Text("\(calendar.component(.day, from: date))")
                                .font(.caption2.bold())
                            if inc > 0 {
                                Text("+\(Int(inc))").font(.system(size: 8)).foregroundStyle(.green).lineLimit(1)
                            }
                            if exp > 0 {
                                Text("-\(Int(exp))").font(.system(size: 8)).foregroundStyle(.red).lineLimit(1)
                            }
                        }
                        .frame(height: 36, alignment: .top)
                        .frame(maxWidth: .infinity)
                        .background(calendar.isDateInToday(date) ? Color.accentColor.opacity(0.15) : Color.clear)
                        .cornerRadius(6)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
        }
    }
}

// MARK: - TAB 4: Settings Menu
struct SettingsView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var showResetAlert = false
    
    var currentMonthExpense: Double {
        let cal = Calendar.current
        return store.transactions
            .filter { $0.type == .expense && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // Appearance & Language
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
                    
                    Picker(store.t("Currency", "貨幣"), selection: $store.currency) {
                        ForEach(["HKD", "USD", "TWD", "CNY", "JPY"], id: \.self) { cur in
                            Text(cur).tag(cur)
                        }
                    }
                    .onChange(of: store.currency) { _, _ in store.save() }
                }
                
                // Monthly Budget Feature
                Section(store.t("Monthly Budget", "每月預算")) {
                    HStack {
                        Text(store.t("Target Limit", "預算上限"))
                        Spacer()
                        TextField("10000", value: $store.monthlyBudget, format: .number)
                            .iOSDecimalPad()
                            .multilineTextAlignment(.trailing)
                            .onChange(of: store.monthlyBudget) { _, _ in store.save() }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: min(currentMonthExpense, store.monthlyBudget), total: max(store.monthlyBudget, 1))
                            .tint(currentMonthExpense > store.monthlyBudget ? .red : .green)
                        Text("\(store.t("Spent this month:", "本月已支出：")) \(store.currency) \(currentMonthExpense, specifier: "%.0f") / \(store.monthlyBudget, specifier: "%.0f")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                // Data Backup & Export
                Section(store.t("Data & Shortcuts", "資料與捷徑")) {
                    ShareLink(item: store.exportCSV(), preview: SharePreview("BudgetExport.csv")) {
                        Label(store.t("Export Transactions (CSV)", "匯出收支紀錄 (CSV)"), systemImage: "square.and.arrow.up")
                    }
                    
                    Button(role: .destructive) {
                        showResetAlert = true
                    } label: {
                        Label(store.t("Reset All Data", "重設所有資料"), systemImage: "trash")
                    }
                }
            }
            .navigationTitle(store.t("Settings", "設定"))
            .alert(store.t("Reset all data?", "確定重設所有資料？"), isPresented: $showResetAlert) {
                Button(store.t("Cancel", "取消"), role: .cancel) {}
                Button(store.t("Reset", "重設"), role: .destructive) { store.resetAllData() }
            }
        }
    }
}

// MARK: - Cross-Platform Helpers (Prevents iOS/macOS Build Errors)
extension Color {
    static var cardBackground: Color {
        #if os(iOS)
        return Color(UIColor.secondarySystemBackground)
        #else
        return Color.gray.opacity(0.12)
        #endif
    }
}

extension View {
    @ViewBuilder
    func iOSDecimalPad() -> some View {
        #if os(iOS)
        self.keyboardType(.decimalPad)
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
}
