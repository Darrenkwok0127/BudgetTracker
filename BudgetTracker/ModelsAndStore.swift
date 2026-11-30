import SwiftUI
import Combine

// MARK: - Language & Theme Enums
enum AppLanguage: String, CaseIterable, Codable {
    case english = "en"
    case traditionalChinese = "zh-Hant"
    
    var displayName: String {
        switch self {
        case .english: return "English"
        case .traditionalChinese: return "繁體中文"
        }
    }
}

enum AppTheme: String, CaseIterable, Codable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Color Palette Helper
enum CategoryColorOption: String, CaseIterable {
    case red, orange, yellow, green, mint, teal, blue, indigo, purple, pink, brown, gray
    
    var color: Color {
        switch self {
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .mint: return .mint
        case .teal: return .teal
        case .blue: return .blue
        case .indigo: return .indigo
        case .purple: return .purple
        case .pink: return .pink
        case .brown: return .brown
        case .gray: return .gray
        }
    }
    
    static func color(from name: String) -> Color {
        CategoryColorOption(rawValue: name)?.color ?? .blue
    }
}

// MARK: - Core Data Models
enum TransactionType: String, Codable, CaseIterable {
    case expense
    case income
    case transfer
}

struct CategoryItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var nameEN: String
    var nameZH: String
    var icon: String
    var type: TransactionType
    var colorName: String
    var subcategories: [String]
    
    var displayColor: Color {
        CategoryColorOption.color(from: colorName)
    }
    
    func localizedName(_ lang: AppLanguage) -> String {
        lang == .english ? nameEN : nameZH
    }
    
    init(id: UUID = UUID(), nameEN: String, nameZH: String, icon: String, type: TransactionType, colorName: String? = nil, subcategories: [String] = []) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.icon = icon
        self.type = type
        self.colorName = colorName ?? (type == .expense ? "red" : "green")
        self.subcategories = subcategories
    }
    
    // Backward-compatible decoding so old saved data still loads
    enum CodingKeys: String, CodingKey {
        case id, nameEN, nameZH, icon, type, colorName, subcategories
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        nameEN = try c.decode(String.self, forKey: .nameEN)
        nameZH = try c.decode(String.self, forKey: .nameZH)
        icon = try c.decode(String.self, forKey: .icon)
        type = try c.decode(TransactionType.self, forKey: .type)
        colorName = try c.decodeIfPresent(String.self, forKey: .colorName) ?? (type == .expense ? "red" : "green")
        subcategories = try c.decodeIfPresent([String].self, forKey: .subcategories) ?? []
    }
}

struct AccountItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var icon: String
    var balance: Double
    var currency: String
    
    init(id: UUID = UUID(), name: String, icon: String, balance: Double, currency: String = "HKD") {
        self.id = id
        self.name = name
        self.icon = icon
        self.balance = balance
        self.currency = currency
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, icon, balance, currency
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        icon = try c.decode(String.self, forKey: .icon)
        balance = try c.decode(Double.self, forKey: .balance)
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "HKD"
    }
}

struct TransactionRecord: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: TransactionType
    var amount: Double
    var date: Date
    var categoryName: String
    var subcategoryName: String?
    var categoryIcon: String
    var accountId: UUID
    var toAccountId: UUID?
    var note: String
    
    init(id: UUID = UUID(), type: TransactionType, amount: Double, date: Date, categoryName: String, subcategoryName: String? = nil, categoryIcon: String, accountId: UUID, toAccountId: UUID? = nil, note: String) {
        self.id = id
        self.type = type
        self.amount = amount
        self.date = date
        self.categoryName = categoryName
        self.subcategoryName = subcategoryName
        self.categoryIcon = categoryIcon
        self.accountId = accountId
        self.toAccountId = toAccountId
        self.note = note
    }
    
    enum CodingKeys: String, CodingKey {
        case id, type, amount, date, categoryName, subcategoryName, categoryIcon, accountId, toAccountId, note
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try c.decode(TransactionType.self, forKey: .type)
        amount = try c.decode(Double.self, forKey: .amount)
        date = try c.decode(Date.self, forKey: .date)
        categoryName = try c.decode(String.self, forKey: .categoryName)
        subcategoryName = try c.decodeIfPresent(String.self, forKey: .subcategoryName)
        categoryIcon = try c.decode(String.self, forKey: .categoryIcon)
        accountId = try c.decode(UUID.self, forKey: .accountId)
        toAccountId = try c.decodeIfPresent(UUID.self, forKey: .toAccountId)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

// MARK: - Persistent Data Store
struct SavedAppData: Codable {
    var categories: [CategoryItem]
    var accounts: [AccountItem]
    var transactions: [TransactionRecord]
    var language: AppLanguage
    var theme: AppTheme
    var currency: String
    var monthlyBudget: Double
}

class BudgetStore: ObservableObject {
    static let shared = BudgetStore()
    static let supportedCurrencies = ["HKD", "USD", "TWD", "CNY", "JPY", "EUR", "GBP"]
    
    @Published var categories: [CategoryItem] = []
    @Published var accounts: [AccountItem] = []
    @Published var transactions: [TransactionRecord] = []
    @Published var language: AppLanguage = .english
    @Published var theme: AppTheme = .system
    @Published var currency: String = "HKD"
    @Published var monthlyBudget: Double = 10000
    
    private let fileURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("BudgetTrackerData.json")
    }()
    
    init() {
        load()
    }
    
    var netWorth: Double {
        accounts.reduce(0) { $0 + $1.balance }
    }
    
    // MARK: - Transactions
    func addTransaction(type: TransactionType, amount: Double, categoryName: String, subcategoryName: String? = nil, categoryIcon: String, accountId: UUID, toAccountId: UUID? = nil, note: String = "", date: Date = Date()) {
        guard amount > 0 else { return }
        
        let cleanSub = (subcategoryName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? subcategoryName : nil
        
        let record = TransactionRecord(
            type: type,
            amount: amount,
            date: date,
            categoryName: categoryName,
            subcategoryName: cleanSub,
            categoryIcon: categoryIcon,
            accountId: accountId,
            toAccountId: toAccountId,
            note: note
        )
        transactions.insert(record, at: 0)
        
        if let idx = accounts.firstIndex(where: { $0.id == accountId }) {
            switch type {
            case .expense:
                accounts[idx].balance -= amount
            case .income:
                accounts[idx].balance += amount
            case .transfer:
                accounts[idx].balance -= amount
                if let toId = toAccountId, let toIdx = accounts.firstIndex(where: { $0.id == toId }) {
                    accounts[toIdx].balance += amount
                }
            }
        }
        save()
    }
    
    func deleteTransaction(_ record: TransactionRecord) {
        if let idx = accounts.firstIndex(where: { $0.id == record.accountId }) {
            switch record.type {
            case .expense:
                accounts[idx].balance += record.amount
            case .income:
                accounts[idx].balance -= record.amount
            case .transfer:
                accounts[idx].balance += record.amount
                if let toId = record.toAccountId, let toIdx = accounts.firstIndex(where: { $0.id == toId }) {
                    accounts[toIdx].balance -= record.amount
                }
            }
        }
        transactions.removeAll { $0.id == record.id }
        save()
    }
    
    func transactions(for accountId: UUID) -> [TransactionRecord] {
        transactions
            .filter { $0.accountId == accountId || $0.toAccountId == accountId }
            .sorted { $0.date > $1.date }
    }
    
    // MARK: - Categories
    func addCategory(nameEN: String, nameZH: String, icon: String, type: TransactionType, colorName: String? = nil, subcategories: [String] = []) {
        categories.append(
            CategoryItem(
                nameEN: nameEN.isEmpty ? nameZH : nameEN,
                nameZH: nameZH.isEmpty ? nameEN : nameZH,
                icon: icon,
                type: type,
                colorName: colorName,
                subcategories: subcategories
            )
        )
        save()
    }
    
    func updateCategory(_ updated: CategoryItem) {
        if let idx = categories.firstIndex(where: { $0.id == updated.id }) {
            categories[idx] = updated
            save()
        }
    }
    
    func deleteCategory(_ item: CategoryItem) {
        categories.removeAll { $0.id == item.id }
        save()
    }
    
    // MARK: - Accounts
    func addAccount(name: String, icon: String, initialBalance: Double, currency: String? = nil) {
        accounts.append(AccountItem(name: name, icon: icon, balance: initialBalance, currency: currency ?? self.currency))
        save()
    }
    
    func updateAccount(_ updated: AccountItem) {
        if let idx = accounts.firstIndex(where: { $0.id == updated.id }) {
            accounts[idx] = updated
            save()
        }
    }
    
    func deleteAccount(_ account: AccountItem) {
        accounts.removeAll { $0.id == account.id }
        save()
    }
    
    func accountName(for id: UUID?) -> String {
        guard let id = id, let acc = accounts.first(where: { $0.id == id }) else { return "-" }
        return acc.name
    }
    
    func accountCurrency(for id: UUID?) -> String {
        guard let id = id, let acc = accounts.first(where: { $0.id == id }) else { return currency }
        return acc.currency
    }
    
    // MARK: - Exact Decimal Formatting (No Rounding)
    func formatExactDecimal(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
    
    // MARK: - Export & Reset
    func exportCSV() -> String {
        var csv = "Date,Type,Category,Subcategory,Account,ToAccount,Amount,Currency,Note\n"
        let df = ISO8601DateFormatter()
        for tx in transactions {
            let sub = tx.subcategoryName ?? ""
            let cur = accountCurrency(for: tx.accountId)
            let line = "\(df.string(from: tx.date)),\(tx.type.rawValue),\(tx.categoryName),\(sub),\(accountName(for: tx.accountId)),\(accountName(for: tx.toAccountId)),\(formatExactDecimal(tx.amount)),\(cur),\"\(tx.note.replacingOccurrences(of: "\"", with: "\"\""))\"\n"
            csv.append(line)
        }
        return csv
    }
    
    func resetAllData() {
        try? FileManager.default.removeItem(at: fileURL)
        setupDefaultData()
        save()
    }
    
    // MARK: - Persistence
    func save() {
        let data = SavedAppData(
            categories: categories,
            accounts: accounts,
            transactions: transactions,
            language: language,
            theme: theme,
            currency: currency,
            monthlyBudget: monthlyBudget
        )
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: fileURL, options: .atomic)
        }
    }
    
    func load() {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(SavedAppData.self, from: data) {
            self.categories = decoded.categories
            self.accounts = decoded.accounts
            self.transactions = decoded.transactions
            self.language = decoded.language
            self.theme = decoded.theme
            self.currency = decoded.currency
            self.monthlyBudget = decoded.monthlyBudget
        } else {
            setupDefaultData()
            save()
        }
    }
    
    private func setupDefaultData() {
        categories = [
            // Expenses
            CategoryItem(nameEN: "Food & Drink", nameZH: "餐飲", icon: "fork.knife", type: .expense, colorName: "orange", subcategories: ["Breakfast", "Lunch", "Dinner", "Coffee"]),
            CategoryItem(nameEN: "Transport", nameZH: "交通", icon: "tram.fill", type: .expense, colorName: "blue", subcategories: ["MTR", "Bus", "Taxi"]),
            CategoryItem(nameEN: "Health", nameZH: "醫療健康", icon: "heart.fill", type: .expense, colorName: "red"),
            CategoryItem(nameEN: "Tax", nameZH: "稅務", icon: "doc.text.fill", type: .expense, colorName: "purple"),
            CategoryItem(nameEN: "Shopping", nameZH: "購物", icon: "bag.fill", type: .expense, colorName: "pink"),
            CategoryItem(nameEN: "Bills", nameZH: "帳單", icon: "bolt.fill", type: .expense, colorName: "yellow"),
            // Income
            CategoryItem(nameEN: "Salary", nameZH: "薪金", icon: "banknote.fill", type: .income, colorName: "green"),
            CategoryItem(nameEN: "Bonus", nameZH: "獎金", icon: "gift.fill", type: .income, colorName: "mint"),
            CategoryItem(nameEN: "Investment", nameZH: "投資", icon: "chart.line.uptrend.xyaxis", type: .income, colorName: "teal"),
            CategoryItem(nameEN: "Side Hustle", nameZH: "兼職", icon: "briefcase.fill", type: .income, colorName: "indigo")
        ]
        accounts = [
            AccountItem(name: "Bank Account 1", icon: "building.columns.fill", balance: 15000, currency: "HKD"),
            AccountItem(name: "Bank Account 2", icon: "building.columns", balance: 5000, currency: "HKD"),
            AccountItem(name: "Wallet (Cash)", icon: "wallet.pass.fill", balance: 1200, currency: "HKD"),
            AccountItem(name: "Credit Card", icon: "creditcard.fill", balance: 0, currency: "HKD"),
            AccountItem(name: "AlipayHK", icon: "qrcode", balance: 800, currency: "HKD")
        ]
        transactions = []
    }
    
    // MARK: - Localization Helper
    func t(_ en: String, _ zh: String) -> String {
        language == .english ? en : zh
    }
}
