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
    var icon: String // SF Symbol name
    var type: TransactionType // .expense or .income
    
    func localizedName(_ lang: AppLanguage) -> String {
        lang == .english ? nameEN : nameZH
    }
}

struct AccountItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var icon: String
    var balance: Double
}

struct TransactionRecord: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: TransactionType
    var amount: Double
    var date: Date
    var categoryName: String
    var categoryIcon: String
    var accountId: UUID
    var toAccountId: UUID? // Used only for transfers
    var note: String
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
@MainActor
class BudgetStore: ObservableObject {
    static let shared = BudgetStore()
    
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
    
    // MARK: - CRUD Operations
    func addTransaction(type: TransactionType, amount: Double, categoryName: String, categoryIcon: String, accountId: UUID, toAccountId: UUID? = nil, note: String = "", date: Date = Date()) {
        guard amount > 0 else { return }
        
        let record = TransactionRecord(
            type: type,
            amount: amount,
            date: date,
            categoryName: categoryName,
            categoryIcon: categoryIcon,
            accountId: accountId,
            toAccountId: toAccountId,
            note: note
        )
        transactions.insert(record, at: 0)
        
        // Update account balances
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
        // Reverse balance impact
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
    
    func addCategory(nameEN: String, nameZH: String, icon: String, type: TransactionType) {
        categories.append(CategoryItem(nameEN: nameEN, nameZH: nameZH.isEmpty ? nameEN : nameZH, icon: icon, type: type))
        save()
    }
    
    func deleteCategory(_ item: CategoryItem) {
        categories.removeAll { $0.id == item.id }
        save()
    }
    
    func addAccount(name: String, icon: String, initialBalance: Double) {
        accounts.append(AccountItem(name: name, icon: icon, balance: initialBalance))
        save()
    }
    
    func accountName(for id: UUID?) -> String {
        guard let id = id, let acc = accounts.first(where: { $0.id == id }) else { return "-" }
        return acc.name
    }
    
    func exportCSV() -> String {
        var csv = "Date,Type,Category,Account,ToAccount,Amount(\(currency)),Note\n"
        let df = ISO8601DateFormatter()
        for tx in transactions {
            let line = "\(df.string(from: tx.date)),\(tx.type.rawValue),\(tx.categoryName),\(accountName(for: tx.accountId)),\(accountName(for: tx.toAccountId)),\(tx.amount),\"\(tx.note.replacingOccurrences(of: "\"", with: "\"\""))\"\n"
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
            CategoryItem(nameEN: "Food & Drink", nameZH: "餐飲", icon: "fork.knife", type: .expense),
            CategoryItem(nameEN: "Transport", nameZH: "交通", icon: "tram.fill", type: .expense),
            CategoryItem(nameEN: "Health", nameZH: "醫療健康", icon: "heart.fill", type: .expense),
            CategoryItem(nameEN: "Tax", nameZH: "稅務", icon: "doc.text.fill", type: .expense),
            CategoryItem(nameEN: "Shopping", nameZH: "購物", icon: "bag.fill", type: .expense),
            CategoryItem(nameEN: "Bills", nameZH: "帳單", icon: "bolt.fill", type: .expense),
            // Income
            CategoryItem(nameEN: "Salary", nameZH: "薪金", icon: "banknote.fill", type: .income),
            CategoryItem(nameEN: "Bonus", nameZH: "獎金", icon: "gift.fill", type: .income),
            CategoryItem(nameEN: "Investment", nameZH: "投資", icon: "chart.line.uptrend.xyaxis", type: .income),
            CategoryItem(nameEN: "Side Hustle", nameZH: "兼職", icon: "briefcase.fill", type: .income)
        ]
        accounts = [
            AccountItem(name: "Bank Account 1", icon: "building.columns.fill", balance: 15000),
            AccountItem(name: "Bank Account 2", icon: "building.columns", balance: 5000),
            AccountItem(name: "Wallet (Cash)", icon: "wallet.pass.fill", balance: 1200),
            AccountItem(name: "Credit Card", icon: "creditcard.fill", balance: 0),
            AccountItem(name: "AlipayHK", icon: "qrcode", balance: 800)
        ]
        transactions = []
    }
    
    // MARK: - Localization Helper
    func t(_ en: String, _ zh: String) -> String {
        language == .english ? en : zh
    }
}
