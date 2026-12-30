import SwiftUI
import Combine
import UserNotifications
import UniformTypeIdentifiers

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

struct LedgerItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var icon: String
}

struct CategoryItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var nameEN: String
    var nameZH: String
    var icon: String
    var type: TransactionType
    var colorName: String
    var subcategories: [String]
    var lastUsedAccountId: UUID?
    var lastUsedAccountBySubcategory: [String: UUID]?
    
    var displayColor: Color {
        CategoryColorOption.color(from: colorName)
    }
    
    func localizedName(_ lang: AppLanguage) -> String {
        lang == .english ? nameEN : nameZH
    }
    
    func preferredAccountId(forSubcategory subcategory: String?) -> UUID? {
        if let sub = subcategory?.trimmingCharacters(in: .whitespacesAndNewlines),
           !sub.isEmpty,
           let subAccId = lastUsedAccountBySubcategory?[sub] {
            return subAccId
        }
        return lastUsedAccountId
    }
    
    init(
        id: UUID = UUID(),
        nameEN: String,
        nameZH: String,
        icon: String,
        type: TransactionType,
        colorName: String? = nil,
        subcategories: [String] = [],
        lastUsedAccountId: UUID? = nil,
        lastUsedAccountBySubcategory: [String: UUID]? = nil
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.icon = icon
        self.type = type
        self.colorName = colorName ?? (type == .expense ? "red" : "green")
        self.subcategories = subcategories
        self.lastUsedAccountId = lastUsedAccountId
        self.lastUsedAccountBySubcategory = lastUsedAccountBySubcategory
    }
    
    enum CodingKeys: String, CodingKey {
        case id, nameEN, nameZH, icon, type, colorName, subcategories, lastUsedAccountId, lastUsedAccountBySubcategory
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
        lastUsedAccountId = try c.decodeIfPresent(UUID.self, forKey: .lastUsedAccountId)
        lastUsedAccountBySubcategory = try c.decodeIfPresent([String: UUID].self, forKey: .lastUsedAccountBySubcategory)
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
    var ledgerId: UUID?
    var note: String
    var recurringPaymentId: UUID?
    
    init(
        id: UUID = UUID(),
        type: TransactionType,
        amount: Double,
        date: Date,
        categoryName: String,
        subcategoryName: String? = nil,
        categoryIcon: String,
        accountId: UUID,
        toAccountId: UUID? = nil,
        ledgerId: UUID? = nil,
        note: String,
        recurringPaymentId: UUID? = nil
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.date = date
        self.categoryName = categoryName
        self.subcategoryName = subcategoryName
        self.categoryIcon = categoryIcon
        self.accountId = accountId
        self.toAccountId = toAccountId
        self.ledgerId = ledgerId
        self.note = note
        self.recurringPaymentId = recurringPaymentId
    }
    
    enum CodingKeys: String, CodingKey {
        case id, type, amount, date, categoryName, subcategoryName, categoryIcon, accountId, toAccountId, ledgerId, note, recurringPaymentId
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
        ledgerId = try c.decodeIfPresent(UUID.self, forKey: .ledgerId)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        recurringPaymentId = try c.decodeIfPresent(UUID.self, forKey: .recurringPaymentId)
    }
}

// MARK: - Recurring Payment Models
enum RecurringFrequency: String, Codable, CaseIterable, Hashable {
    case daily
    case weekly
    case biweekly
    case monthly
    case quarterly
    case yearly
    
    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .daily: return lang == .english ? "Daily" : "每日"
        case .weekly: return lang == .english ? "Weekly" : "每週"
        case .biweekly: return lang == .english ? "Every 2 Weeks" : "每兩週"
        case .monthly: return lang == .english ? "Monthly" : "每月"
        case .quarterly: return lang == .english ? "Quarterly" : "每季"
        case .yearly: return lang == .english ? "Yearly" : "每年"
        }
    }
    
    func nextDate(from startDate: Date, occurrenceIndex: Int, calendar: Calendar = .current) -> Date {
        guard occurrenceIndex > 0 else { return startDate }
        switch self {
        case .daily:
            return calendar.date(byAdding: .day, value: occurrenceIndex, to: startDate) ?? startDate
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: occurrenceIndex, to: startDate) ?? startDate
        case .biweekly:
            return calendar.date(byAdding: .weekOfYear, value: occurrenceIndex * 2, to: startDate) ?? startDate
        case .monthly:
            return calendar.date(byAdding: .month, value: occurrenceIndex, to: startDate) ?? startDate
        case .quarterly:
            return calendar.date(byAdding: .month, value: occurrenceIndex * 3, to: startDate) ?? startDate
        case .yearly:
            return calendar.date(byAdding: .year, value: occurrenceIndex, to: startDate) ?? startDate
        }
    }
    
    var monthlyEquivalentFactor: Double {
        switch self {
        case .daily: return 30.0
        case .weekly: return 52.0 / 12.0
        case .biweekly: return 26.0 / 12.0
        case .monthly: return 1.0
        case .quarterly: return 1.0 / 3.0
        case .yearly: return 1.0 / 12.0
        }
    }
}

struct RecurringPayment: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var type: TransactionType
    var amount: Double
    var categoryName: String
    var subcategoryName: String?
    var categoryIcon: String
    var accountId: UUID
    var toAccountId: UUID?
    var ledgerId: UUID?
    var note: String
    var frequency: RecurringFrequency
    var startDate: Date
    var nextDueDate: Date
    var endDate: Date?
    var occurrenceIndex: Int
    var isActive: Bool
    var autoPost: Bool
    var lastProcessedDate: Date?
    
    init(
        id: UUID = UUID(),
        title: String,
        type: TransactionType,
        amount: Double,
        categoryName: String,
        subcategoryName: String? = nil,
        categoryIcon: String,
        accountId: UUID,
        toAccountId: UUID? = nil,
        ledgerId: UUID? = nil,
        note: String = "",
        frequency: RecurringFrequency = .monthly,
        startDate: Date = Date(),
        nextDueDate: Date? = nil,
        endDate: Date? = nil,
        occurrenceIndex: Int = 0,
        isActive: Bool = true,
        autoPost: Bool = true,
        lastProcessedDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.type = type
        self.amount = amount
        self.categoryName = categoryName
        self.subcategoryName = subcategoryName
        self.categoryIcon = categoryIcon
        self.accountId = accountId
        self.toAccountId = toAccountId
        self.ledgerId = ledgerId
        self.note = note
        self.frequency = frequency
        self.startDate = startDate
        self.nextDueDate = nextDueDate ?? frequency.nextDate(from: startDate, occurrenceIndex: occurrenceIndex)
        self.endDate = endDate
        self.occurrenceIndex = occurrenceIndex
        self.isActive = isActive
        self.autoPost = autoPost
        self.lastProcessedDate = lastProcessedDate
    }
    
    enum CodingKeys: String, CodingKey {
        case id, title, type, amount, categoryName, subcategoryName, categoryIcon
        case accountId, toAccountId, ledgerId, note, frequency
        case startDate, nextDueDate, endDate, occurrenceIndex
        case isActive, autoPost, lastProcessedDate
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        type = try c.decode(TransactionType.self, forKey: .type)
        amount = try c.decode(Double.self, forKey: .amount)
        categoryName = try c.decode(String.self, forKey: .categoryName)
        subcategoryName = try c.decodeIfPresent(String.self, forKey: .subcategoryName)
        categoryIcon = try c.decode(String.self, forKey: .categoryIcon)
        accountId = try c.decode(UUID.self, forKey: .accountId)
        toAccountId = try c.decodeIfPresent(UUID.self, forKey: .toAccountId)
        ledgerId = try c.decodeIfPresent(UUID.self, forKey: .ledgerId)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        frequency = try c.decodeIfPresent(RecurringFrequency.self, forKey: .frequency) ?? .monthly
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate) ?? Date()
        occurrenceIndex = try c.decodeIfPresent(Int.self, forKey: .occurrenceIndex) ?? 0
        nextDueDate = try c.decodeIfPresent(Date.self, forKey: .nextDueDate) ?? frequency.nextDate(from: startDate, occurrenceIndex: occurrenceIndex)
        endDate = try c.decodeIfPresent(Date.self, forKey: .endDate)
        isActive = try c.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        autoPost = try c.decodeIfPresent(Bool.self, forKey: .autoPost) ?? true
        lastProcessedDate = try c.decodeIfPresent(Date.self, forKey: .lastProcessedDate)
    }
}

// MARK: - Shortcut Classification Rule Models
enum ShortcutAmountMatchMode: String, Codable, CaseIterable, Hashable {
    case any
    case exactList
    case range
    
    func localizedTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .any: return lang == .english ? "Any Amount" : "不限金額"
        case .exactList: return lang == .english ? "Specific Price(s)" : "指定金額"
        case .range: return lang == .english ? "Amount Range" : "金額範圍"
        }
    }
}

struct ShortcutRule: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var isEnabled: Bool
    var keywords: [String]
    var amountMatchMode: ShortcutAmountMatchMode
    var matchAmounts: [Double]
    var minAmount: Double?
    var maxAmount: Double?
    var accountFilterId: UUID?
    var targetType: TransactionType
    var targetCategoryId: UUID?
    var targetCategoryName: String
    var targetSubcategory: String?
    var targetAccountId: UUID?
    var autoConfirm: Bool
    
    init(
        id: UUID = UUID(),
        name: String = "",
        isEnabled: Bool = true,
        keywords: [String] = [],
        amountMatchMode: ShortcutAmountMatchMode = .any,
        matchAmounts: [Double] = [],
        minAmount: Double? = nil,
        maxAmount: Double? = nil,
        accountFilterId: UUID? = nil,
        targetType: TransactionType = .expense,
        targetCategoryId: UUID? = nil,
        targetCategoryName: String,
        targetSubcategory: String? = nil,
        targetAccountId: UUID? = nil,
        autoConfirm: Bool = false
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.keywords = keywords
        self.amountMatchMode = amountMatchMode
        self.matchAmounts = matchAmounts
        self.minAmount = minAmount
        self.maxAmount = maxAmount
        self.accountFilterId = accountFilterId
        self.targetType = targetType
        self.targetCategoryId = targetCategoryId
        self.targetCategoryName = targetCategoryName
        self.targetSubcategory = targetSubcategory
        self.targetAccountId = targetAccountId
        self.autoConfirm = autoConfirm
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, isEnabled, keywords, amountMatchMode, matchAmounts
        case minAmount, maxAmount, accountFilterId
        case targetType, targetCategoryId, targetCategoryName, targetSubcategory, targetAccountId, autoConfirm
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        keywords = try c.decodeIfPresent([String].self, forKey: .keywords) ?? []
        amountMatchMode = try c.decodeIfPresent(ShortcutAmountMatchMode.self, forKey: .amountMatchMode) ?? .any
        matchAmounts = try c.decodeIfPresent([Double].self, forKey: .matchAmounts) ?? []
        minAmount = try c.decodeIfPresent(Double.self, forKey: .minAmount)
        maxAmount = try c.decodeIfPresent(Double.self, forKey: .maxAmount)
        accountFilterId = try c.decodeIfPresent(UUID.self, forKey: .accountFilterId)
        targetType = try c.decodeIfPresent(TransactionType.self, forKey: .targetType) ?? .expense
        targetCategoryId = try c.decodeIfPresent(UUID.self, forKey: .targetCategoryId)
        targetCategoryName = try c.decodeIfPresent(String.self, forKey: .targetCategoryName) ?? ""
        targetSubcategory = try c.decodeIfPresent(String.self, forKey: .targetSubcategory)
        targetAccountId = try c.decodeIfPresent(UUID.self, forKey: .targetAccountId)
        autoConfirm = try c.decodeIfPresent(Bool.self, forKey: .autoConfirm) ?? false
    }
}

struct NotificationClassificationResult {
    var category: CategoryItem?
    var categoryName: String
    var categoryIcon: String
    var subcategoryName: String?
    var overrideAccountId: UUID?
    var matchedRule: ShortcutRule?
}

struct IgnoredNotificationLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var appName: String
    var title: String
    var subtitle: String
    var body: String
    var reason: String
    
    var displayText: String {
        let joined = [title, subtitle, body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " • ")
        return joined.isEmpty ? appName : joined
    }
}

struct UndoActionBanner: Identifiable, Equatable {
    enum Kind: Equatable {
        case deletedTransaction(TransactionRecord)
        case dismissedPending(TransactionRecord, originalIndex: Int)
        case clearedAllPending([TransactionRecord])
    }
    
    let id = UUID()
    let message: String
    let kind: Kind
}

// MARK: - Persistent Data Container
struct SavedAppData: Codable {
    var categories: [CategoryItem]
    var accounts: [AccountItem]
    var transactions: [TransactionRecord]
    var pendingTransactions: [TransactionRecord]?
    var recurringPayments: [RecurringPayment]?
    var shortcutRules: [ShortcutRule]?
    var ignoredNotifications: [IgnoredNotificationLog]?
    var ledgers: [LedgerItem]?
    var activeLedgerId: UUID?
    var language: AppLanguage
    var theme: AppTheme
    var currency: String
    var monthlyBudget: Double
    var isMonthlyBudgetEnabled: Bool?
    var isAutoSaveCapturedPayments: Bool?
    var notifyOnAutoCapture: Bool?
    var customShortcutURL: String?
}

// MARK: - Full Backup File Document (.json)
struct BudgetBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    
    init(data: Data = Data()) {
        self.data = data
    }
    
    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }
    
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Cached Formatters, Regexes & Detection Constants
private enum DetectionCache {
    static let exactDecimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter
    }()
    
    static let isoDateFormatter = ISO8601DateFormatter()
    
    static let jsonEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        return encoder
    }()
    
    static let jsonDecoder = JSONDecoder()
    
    private static func compile(_ pattern: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression {
        // Patterns are static literals verified at development time
        return try! NSRegularExpression(pattern: pattern, options: options)
    }
    
    static let incomePlusPrefixRegex = compile(#"\+\s*(?:hkd\$|hk\$|aud\$|a\$|au\$|hkd|aud|usd|\$|港元|港幣|澳元|澳幣)?\s*[0-9]"#)
    
    static let promoRegexes: [NSRegularExpression] = [
        compile(#"(?:高達|up\s+to)\s*(?:hkd\$|hk\$|aud\$|a\$|au\$|us\$|\$)?\s*[0-9,]+(?:\.[0-9]+)?%?"#),
        compile(#"(?:低至|as\s+low\s+as)\s*[0-9]+(?:\.[0-9]+)?\s*(?:折|%)"#),
        compile(#"[0-9]+(?:\.[0-9]+)?\s*%\s*(?:off|discount)"#),
        compile(#"(?:可賺|賺取|可享|即享|即減|即搶|即賺|解鎖).{0,24}(?:\$|hk\$|hkd|獎賞|回贈|禮遇|折扣|優惠)"#)
    ]
    
    static let discountFoldRegex = compile(#"[0-9]+(?:\.[0-9]+)?\s*折"#)
    
    static let balanceTextRegex = compile(#"(?:你的新餘額為|新餘額為|剩餘餘額為|最新餘額為|餘額為|new balance(?:\s+is)?|remaining balance(?:\s+is)?|available balance(?:\s+is)?)\s*(?:HKD\$|HK\$|AUD\$|A\$|AU\$|HKD|AUD|USD|\$|港元|港幣|澳元)?\s*[0-9,]+(?:\.[0-9]+)?[。.]?"#)
    
    static let memoTextRegex = compile(#"(?:轉賬訊息為|轉帳訊息為|付款訊息為|備註為|message\s*[:：]|memo\s*[:：]|note\s*[:：]|reference\s*[:：]).*$"#)
    
    static let noiseRegexes: [NSRegularExpression] = [
        compile(#"[0-9]{2,4}-[0-9xX*]{3,8}-[0-9xX*]{2,6}"#, options: []),
        compile(#"[0-9]{4}[-/][0-9]{1,2}[-/][0-9]{1,2}"#, options: []),
        compile(#"[0-9]{1,2}[-/][0-9]{1,2}[-/][0-9]{2,4}"#, options: []),
        compile(#"[0-9]{1,2}:[0-9]{2}(?::[0-9]{2})?"#, options: [])
    ]
    
    static let amountRegexes: [NSRegularExpression] = [
        compile(#"(?:HKD\$|HK\$|AUD\$|A\$|AU\$|US\$|HKD|AUD|USD|RMB|CNY|港元|港幣|澳元|澳幣|\$)\s*([0-9]+(?:,[0-9]{3})*(?:\.[0-9]+)?)"#),
        compile(#"([0-9]+(?:,[0-9]{3})*(?:\.[0-9]+)?)\s*(?:HKD|AUD|USD|RMB|CNY|港元|港幣|澳元|澳幣|元)"#),
        compile(#"(?<![0-9.])([0-9]+(?:,[0-9]{3})*\.[0-9]{1,2})(?![0-9.])"#, options: [])
    ]
    
    static let cardEndingRegex = compile(#"(?:ending(?:\s+in)?|last\s*4(?:\s*digits)?|card\s*(?:no\.?|number|#)?|尾數|末四位|最後四位|卡號|[*•xX]{2,})\s*[:：#\-]?\s*([0-9]{2,4})(?![0-9])"#)
    
    static let currencyPatterns: [(code: String, regex: NSRegularExpression)] = [
        ("HKD", compile(#"(?:hkd\$|hk\$|\bhkd\b|港元|港幣)"#)),
        ("AUD", compile(#"(?:aud\$|au\$|a\$|\baud\b|澳元|澳幣)"#)),
        ("USD", compile(#"(?:usd\$|us\$|\busd\b|美元|美金)"#)),
        ("TWD", compile(#"(?:twd\$|nt\$|\btwd\b|新台幣|台幣|臺幣)"#)),
        ("CNY", compile(#"(?:cn¥|\bcny\b|\brmb\b|人民幣)"#)),
        ("JPY", compile(#"(?:jp¥|\bjpy\b|日圓|日元)"#)),
        ("EUR", compile(#"(?:€|\beur\b|歐元|歐羅)"#)),
        ("GBP", compile(#"(?:£|\bgbp\b|英鎊)"#))
    ]
    
    static let transferKeywords = [
        "auto-add value", "auto add value", "top up", "top-up", "reloaded",
        "自動增值", "已增值", "八達通增值", "增值：", "增值:", "增值",
        "轉帳至自己", "轉賬至自己", "內部轉帳", "內部轉賬"
    ]
    
    static let strongExpensePhrases = [
        "您已向", "你已向",
        "從您的戶口", "從你的戶口", "從您戶口", "從你戶口",
        "您已支付", "你已支付", "您已付款", "你已付款",
        "透過直接付款授權", "直接付款授權", "direct debit",
        "you paid", "you sent", "you transferred"
    ]
    
    static let strongIncomePhrases = [
        "向您轉賬", "向您轉帳", "向您付款", "向您過數",
        "轉賬給您", "轉帳給您", "轉數給您", "付給您", "過數給您", "給了您",
        "向你轉賬", "向你轉帳", "向你付款", "向你過數",
        "轉賬給你", "轉帳給你", "轉數給你", "付給你", "過數給你", "過數比你", "給了你",
        "已轉賬至您", "已轉帳至您", "轉入您的", "存入您的",
        "已轉賬至你", "已轉帳至你", "轉入你的", "存入你的",
        "paid you", "has paid you", "sent you", "transferred to you",
        "to your account", "into your account", "to your payme", "to your wallet",
        "you've got", "got money", "you received", "have received", "has received",
        "received from", "payment from", "money from", "transfer from"
    ]
    
    static let secondaryExpenseKeywords = ["支付至", "支付", "付款至", "付款", "扣款", "deducted"]
    
    static let secondaryIncomeKeywords = [
        "收到", "已收到", "收款", "已收款", "收妥", "入帳", "入賬", "入數",
        "存入", "已存入", "退款", "回贈", "現金回贈", "獎賞",
        "credited", "deposited", "deposit", "refund", "cashback", "rebate", "fps receipt", "incoming"
    ]
    
    static let hardIgnoreKeywords = [
        "otp", "one-time password", "驗證碼", "verification code",
        "security alert", "保安提示", "登入", "logged in", "login", "密碼", "password",
        "電子結單", "電子通知書", "月結單", "結單已發出", "通知書",
        "estatement", "e-statement", "eadvice", "e-advice",
        "statement is ready", "statement available", "account statement",
        "已讀取卡", "沒有收費"
    ]
    
    static let completedTxSignals = [
        "向您轉賬", "向您轉帳", "向你轉賬", "向你轉帳", "轉賬訊息為", "轉帳訊息為",
        "已轉賬至您", "已轉帳至您", "已轉賬至你", "已轉帳至你",
        "您已支付", "你已支付", "您已付款", "你已付款", "您已向", "你已向",
        "從您的戶口", "從你的戶口", "透過直接付款授權", "direct debit",
        "你的新餘額為", "新餘額為", "new balance is", "remaining balance is",
        "auto-add value", "auto add value", "自動增值", "已增值",
        "已存入您的", "已存入你的", "credited to your", "deposited into your",
        "you paid", "paid you", "has paid you", "sent you", "transferred to you",
        "you received", "have received", "has received", "refund of"
    ]
    
    static let strongPromoKeywords = [
        "promotion", "優惠", "coupon", "優惠券", "現金券", "禮券",
        "享高達", "獎賞高達", "回贈高達", "獎賞錢", "迎新", "迎新獎賞", "迎新優惠", "迎新禮遇",
        "折扣", "限時優惠", "專屬優惠", "專屬禮遇", "推廣優惠", "推廣活動", "推廣",
        "抽獎", "大抽獎", "獎品", "禮遇",
        "立即加入", "立即申請", "立即登記", "立即開立", "立即體驗", "立即領取", "立即搶", "立即預訂", "立即了解",
        "了解更多", "詳情請瀏覽", "條款及細則", "受條款及細則約束",
        "買賣差價", "尊尚兌匯", "外匯優惠", "免息分期", "私人貸款", "稅務貸款", "實際年利率", "借定唔借", "投資涉及風險",
        "welcome offer", "welcome bonus", "welcome reward",
        "limited time", "limited-time", "exclusive offer", "special offer", "bonus offer", "cashback offer", "rebate offer",
        "apply now", "join now", "sign up now", "register now", "enroll now", "claim now", "unlock now",
        "learn more", "find out more", "tap to claim", "tap to unlock",
        "lucky draw", "promo code", "promotional", "sponsored", "advertisement",
        "terms apply", "t&c apply", "t&cs apply", "terms & conditions apply", "terms and conditions apply",
        "discount", "apr as low as"
    ]
    
    static let ctaSignals = [
        "立即", "馬上", "即刻", "解鎖", "搶先", "尊享", "特選", "專屬", "限時",
        "推薦好友", "推薦獎賞", "邀請", "開戶", "申請", "登記", "領取",
        "unlock", "exclusive", "refer a friend", "new customer", "activate now", "don't miss", "hurry"
    ]
    
    static let conditionalRewardSignals = [
        "可享", "可獲", "可賺", "即可", "即享", "有機會", "最高", "積分", "印花",
        "rewardcash", "bonus points", "chance to win", "eligible", "qualify", "earn "
    ]
    
    static let promoEmojis: Set<Character> = ["🎁", "🎉", "🔥", "✨", "🚀", "📣", "📢", "🏷", "🎊", "💎", "🥳", "🤑", "👇", "👉", "💥"]
    
    static let transportKeys = ["kmb", "citybus", "mtr", "bus", "minibus", "tram", "ferry", "uber", "taxi", "九巴", "城巴", "鐵路", "港鐵", "巴士", "小巴", "電車", "渡輪"]
    static let foodKeys = ["mcdonald", "starbucks", "cafe", "restaurant", "coffee", "fairwood", "maxim", "7-eleven", "circle k", "foodpanda", "keeta", "tamjai", "譚仔", "大家樂", "大快活", "麥當勞", "餐", "茶記", "咖啡", "消費"]
    
    static let subcategoryAliasGroups: [(textTriggers: [String], excludedText: [String], subKeys: [String], excludedSubKeys: [String])] = [
        (["minibus", "mini bus", "小巴", "專線小巴"], [], ["minibus", "mini bus", "小巴"], []),
        (["kmb", "citybus", "bus", "巴士", "九巴", "城巴", "龍運", "lwb", "nlb"], ["minibus", "mini bus", "小巴"], ["bus", "巴士", "kmb", "citybus", "九巴", "城巴"], ["minibus", "mini bus", "小巴"]),
        (["mtr", "港鐵", "地鐵", "輕鐵", "light rail", "airport express", "機場快線"], [], ["mtr", "港鐵", "地鐵", "輕鐵"], []),
        (["taxi", "的士"], [], ["taxi", "的士"], []),
        (["tram", "電車", "叮叮"], [], ["tram", "電車"], []),
        (["ferry", "渡輪", "天星小輪", "star ferry"], [], ["ferry", "渡輪", "船"], []),
        (["breakfast", "早餐"], [], ["breakfast", "早餐"], []),
        (["lunch", "午餐", "晏晝"], [], ["lunch", "午餐", "晏晝"], []),
        (["dinner", "晚餐", "夜晚飯"], [], ["dinner", "晚餐", "夜晚飯"], []),
        (["coffee", "starbucks", "pacific coffee", "cafe", "咖啡", "奶茶", "飲品", "嘢飲", "drink"], [], ["coffee", "咖啡", "嘢飲", "飲品", "drink"], []),
        (["dessert", "甜品", "糖水", "雪糕", "cake"], [], ["dessert", "甜品"], []),
        (["snack", "小食"], [], ["snack", "小食"], [])
    ]
    
    // Non-overlapping brand groups so "中銀" never ties with "HSBC" over generic "轉數快"
    static let accountBrandGroups: [(textKeywords: [String], accountKeywords: [String])] = [
        (["octopus", "八達通"], ["octopus", "八達通"]),
        (["alipayhk", "alipay hk", "alipay", "支付寶"], ["alipayhk", "alipay", "支付寶"]),
        (["wechat pay", "wechatpay", "微信支付", "微信"], ["wechat", "微信"]),
        (["payme"], ["payme"]),
        (["tap & go", "tap&go", "tap and go", "拍住賞"], ["tap & go", "tap&go", "拍住賞"]),
        (["hsbc", "匯豐", "滙豐", "everymile", "reward+"], ["hsbc", "匯豐", "滙豐"]),
        (["bochk", "bank of china", "中銀", "中國銀行"], ["bochk", "boc", "中銀", "中國銀行"]),
        (["hang seng", "hangseng", "恒生", "恆生", "mmpower", "enjoy"], ["hang seng", "hangseng", "恒生", "恆生"]),
        (["mox"], ["mox"]),
        (["za bank", "zabank", "za card", "眾安"], ["za bank", "zabank", "za", "眾安"]),
        (["standard chartered", "scb", "渣打", "cathay"], ["standard chartered", "scb", "渣打"]),
        (["citibank", "citi", "花旗"], ["citibank", "citi", "花旗"]),
        (["dbs", "星展", "eminent"], ["dbs", "星展"]),
        (["livi"], ["livi"]),
        (["welab", "匯立"], ["welab", "匯立"]),
        (["ant bank", "螞蟻銀行"], ["ant bank", "螞蟻"]),
        (["commbank", "commonwealth bank", "cba"], ["commbank", "cba", "commonwealth"]),
        (["bea", "東亞"], ["bea", "東亞"]),
        (["cmb wing lung", "wing lung", "招商永隆", "永隆"], ["wing lung", "永隆"]),
        (["citic", "中信"], ["citic", "中信"]),
        (["visa"], ["visa"]),
        (["mastercard", "master card"], ["mastercard", "master"]),
        (["amex", "american express", "美國運通"], ["amex", "american express", "運通"]),
        (["unionpay", "銀聯"], ["unionpay", "銀聯"]),
        (["kmb", "九巴", "citybus", "城巴", "mtr", "港鐵", "鐵路"], ["octopus", "八達通"])
    ]
    
    static let genericAccountStopWords: Set<String> = [
        "bank", "銀行", "card", "信用卡", "credit", "debit",
        "account", "acc", "戶口", "帳戶", "wallet", "銀包", "錢包",
        "cash", "現金", "my", "the", "hk", "au", "hkd", "aud", "usd", "twd", "cny", "jpy", "eur", "gbp",
        "pay", "cardholder", "personal", "main", "savings", "cheque", "checking"
    ]
    
    static let weakAccountTypeHints: [(textKeywords: [String], accountKeywords: [String])] = [
        (["轉數快", "fps", "直接付款授權", "direct debit"], ["bank", "銀行", "hsbc", "bochk", "hang seng", "mox", "za"]),
        (["apple pay", "google pay", "信用卡", "credit card", "visa", "mastercard", "amex"], ["credit", "card", "信用卡"])
    ]
}

// MARK: - Main Store
class BudgetStore: ObservableObject {
    static let shared = BudgetStore()
    static let supportedCurrencies = ["HKD", "AUD", "USD", "TWD", "CNY", "JPY", "EUR", "GBP"]
    
    @Published var categories: [CategoryItem] = []
    @Published var accounts: [AccountItem] = []
    @Published var transactions: [TransactionRecord] = []
    @Published var pendingTransactions: [TransactionRecord] = []
    @Published var recurringPayments: [RecurringPayment] = []
    @Published var shortcutRules: [ShortcutRule] = []
    @Published var ignoredNotifications: [IgnoredNotificationLog] = []
    @Published var activeUndoBanner: UndoActionBanner? = nil
    @Published var ledgers: [LedgerItem] = []
    
    static let maxIgnoredLogCount = 20
    private var undoDismissTask: Task<Void, Never>? = nil
    @Published var activeLedgerId: UUID = UUID()
    @Published var language: AppLanguage = .english
    @Published var theme: AppTheme = .system
    @Published var currency: String = "HKD"
    @Published var monthlyBudget: Double = 10000
    @Published var isMonthlyBudgetEnabled: Bool = true
    
    // Payment Capture Settings (Default: Pending Area in Main Menu)
    @Published var isAutoSaveCapturedPayments: Bool = false
    @Published var notifyOnAutoCapture: Bool = true
    @Published var customShortcutURL: String = ""
    
    // Shared App Group ID (must match Signing & Capabilities -> App Groups)
    static let appGroupID = "group.com.mybudgettracker.shared"
    
    // Primary local file inside App Sandbox Documents/ (visible in Xcode Download Container & Files app)
    let localDocsFileURL: URL = {
        let localDocs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return localDocs.appendingPathComponent("BudgetTrackerData.json")
    }()
    
    // Rolling fallback copy inside Library/Application Support/ (also included in Xcode Download Container)
    private let rollingBackupFileURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent("BudgetTrackerData_backup.json")
    }()
    
    // Shared App Group file (for App Shortcuts)
    private let sharedGroupFileURL: URL? = {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: BudgetStore.appGroupID)?
            .appendingPathComponent("BudgetTrackerData.json")
    }()
    
    @Published private(set) var lastSavedAt: Date? = nil
    
    init() {
        load()
    }
    
    var netWorth: Double {
        let total = accounts.reduce(Decimal(0)) { partial, acc in
            partial + (Decimal(string: formatExactDecimal(acc.balance)) ?? Decimal(acc.balance))
        }
        return NSDecimalNumber(decimal: total).doubleValue
    }

    // Exact base-10 addition/subtraction (prevents 164.70000000000002 drift)
    private func exactAdd(_ a: Double, _ b: Double) -> Double {
        let decA = Decimal(string: formatExactDecimal(a)) ?? Decimal(a)
        let decB = Decimal(string: formatExactDecimal(b)) ?? Decimal(b)
        return NSDecimalNumber(decimal: decA + decB).doubleValue
    }

    private func insertTransactionSorted(_ record: TransactionRecord) {
        if let idx = transactions.firstIndex(where: { $0.date <= record.date }) {
            transactions.insert(record, at: idx)
        } else {
            transactions.append(record)
        }
    }

    func cleanDecimal(_ value: Double) -> Double {
            Double(formatExactDecimal(value)) ?? value
        }
    
    var activeLedger: LedgerItem? {
        ledgers.first(where: { $0.id == activeLedgerId }) ?? ledgers.first
    }
    
    var activeLedgerTransactions: [TransactionRecord] {
        let defaultId = ledgers.first?.id
        return transactions.filter { tx in
            let txLedger = tx.ledgerId ?? defaultId
            return txLedger == activeLedgerId
        }
    }
    
    var activeLedgerRecurringPayments: [RecurringPayment] {
        let defaultId = ledgers.first?.id
        return recurringPayments
            .filter { ($0.ledgerId ?? defaultId) == activeLedgerId }
            .sorted { lhs, rhs in
                if lhs.isActive != rhs.isActive {
                    return lhs.isActive && !rhs.isActive
                }
                return lhs.nextDueDate < rhs.nextDueDate
            }
    }
    
    // MARK: - Ledgers
    func switchLedger(direction: Int) {
        guard ledgers.count > 1,
              let idx = ledgers.firstIndex(where: { $0.id == activeLedgerId }) else { return }
        let nextIdx = (idx + direction + ledgers.count) % ledgers.count
        activeLedgerId = ledgers[nextIdx].id
        save()
    }
    
    func addLedger(name: String, icon: String = "book.closed.fill") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let ledger = LedgerItem(name: trimmed, icon: icon)
        ledgers.append(ledger)
        activeLedgerId = ledger.id
        save()
    }
    
    func deleteLedger(_ ledger: LedgerItem) {
        guard ledgers.count > 1 else { return }
        ledgers.removeAll { $0.id == ledger.id }
        if activeLedgerId == ledger.id, let first = ledgers.first {
            activeLedgerId = first.id
        }
        save()
    }
    
    // MARK: - Transactions & Pending Confirmation
    func addTransaction(
        type: TransactionType,
        amount: Double,
        categoryName: String,
        subcategoryName: String? = nil,
        categoryIcon: String,
        accountId: UUID,
        toAccountId: UUID? = nil,
        note: String = "",
        date: Date = Date(),
        categoryId: UUID? = nil,
        recurringPaymentId: UUID? = nil
    ) {
        guard amount > 0 else { return }
        let cleanSub = (subcategoryName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? subcategoryName : nil
        
        let record = TransactionRecord(
            type: type,
            amount: cleanDecimal(amount),
            date: date,
            categoryName: categoryName,
            subcategoryName: cleanSub,
            categoryIcon: categoryIcon,
            accountId: accountId,
            toAccountId: toAccountId,
            ledgerId: activeLedgerId,
            note: note,
            recurringPaymentId: recurringPaymentId
        )
        insertTransactionSorted(record)
        
        if let catId = categoryId {
            recordLastUsedAccount(accountId: accountId, categoryId: catId, subcategoryName: cleanSub)
        }
        
        applyBalanceImpact(for: record, reverse: false)
        save()
    }
    
    private func recordLastUsedAccount(accountId: UUID, categoryId: UUID, subcategoryName: String?) {
        guard let catIdx = categories.firstIndex(where: { $0.id == categoryId }) else { return }
        categories[catIdx].lastUsedAccountId = accountId
        if let sub = subcategoryName?.trimmingCharacters(in: .whitespacesAndNewlines), !sub.isEmpty {
            var map = categories[catIdx].lastUsedAccountBySubcategory ?? [:]
            map[sub] = accountId
            categories[catIdx].lastUsedAccountBySubcategory = map
        }
    }
    
    private func recordLastUsedAccount(for record: TransactionRecord) {
        guard record.type == .expense || record.type == .income else { return }
        guard accounts.contains(where: { $0.id == record.accountId }) else { return }
        guard let matchedCat = categories.first(where: {
            $0.type == record.type && ($0.nameEN == record.categoryName || $0.nameZH == record.categoryName)
        }) else { return }
        recordLastUsedAccount(accountId: record.accountId, categoryId: matchedCat.id, subcategoryName: record.subcategoryName)
    }
    
    func updateTransaction(_ original: TransactionRecord, with updated: TransactionRecord) {
        guard updated.amount > 0,
              let idx = transactions.firstIndex(where: { $0.id == original.id }) else { return }
        applyBalanceImpact(for: original, reverse: true)
        transactions[idx] = updated
        transactions.sort { $0.date > $1.date }
        applyBalanceImpact(for: updated, reverse: false)
        save()
    }
    
    func deleteTransaction(_ record: TransactionRecord, allowUndo: Bool = true) {
        guard let idx = transactions.firstIndex(where: { $0.id == record.id }) else { return }
        let removed = transactions.remove(at: idx)
        applyBalanceImpact(for: removed, reverse: true)
        save()
        if allowUndo {
            let label = removed.type == .transfer
                ? t("Transfer", "轉帳")
                : (removed.subcategoryName.map { "\(removed.categoryName) • \($0)" } ?? removed.categoryName)
            presentUndo(
                message: t("Deleted \"\(label)\"", "已刪除「\(label)」"),
                kind: .deletedTransaction(removed)
            )
        }
    }
    
    @discardableResult
    func duplicateTransaction(_ original: TransactionRecord, date: Date = Date()) -> TransactionRecord? {
        guard original.amount > 0,
              accounts.contains(where: { $0.id == original.accountId }) else { return nil }
        if original.type == .transfer {
            guard let toId = original.toAccountId,
                  toId != original.accountId,
                  accounts.contains(where: { $0.id == toId }) else { return nil }
        }
        
        let copy = TransactionRecord(
            type: original.type,
            amount: cleanDecimal(original.amount),
            date: date,
            categoryName: original.categoryName,
            subcategoryName: original.subcategoryName,
            categoryIcon: original.categoryIcon,
            accountId: original.accountId,
            toAccountId: original.type == .transfer ? original.toAccountId : nil,
            ledgerId: original.ledgerId ?? activeLedgerId,
            note: original.note,
            recurringPaymentId: nil
        )
        insertTransactionSorted(copy)
        applyBalanceImpact(for: copy, reverse: false)
        save()
        return copy
    }
    
    func confirmPendingTransaction(_ updatedRecord: TransactionRecord) {
        guard updatedRecord.amount > 0 else { return }
        pendingTransactions.removeAll { $0.id == updatedRecord.id }
        clearPendingNotification(for: updatedRecord.id)
        insertTransactionSorted(updatedRecord)
        recordLastUsedAccount(for: updatedRecord)
        applyBalanceImpact(for: updatedRecord, reverse: false)
        save()
    }
    
    @discardableResult
    func confirmAllPendingTransactions() -> Int {
        let validItems = pendingTransactions.filter { $0.amount > 0 }
        guard !validItems.isEmpty else { return 0 }
        let confirmedIds = Set(validItems.map { $0.id })
        for item in validItems {
            clearPendingNotification(for: item.id)
            transactions.insert(item, at: 0)
            recordLastUsedAccount(for: item)
            applyBalanceImpact(for: item, reverse: false)
        }
        pendingTransactions.removeAll { confirmedIds.contains($0.id) }
        transactions.sort { $0.date > $1.date }
        save()
        return validItems.count
    }
    
    func dismissPendingTransaction(_ pending: TransactionRecord, allowUndo: Bool = true) {
        guard let idx = pendingTransactions.firstIndex(where: { $0.id == pending.id }) else { return }
        let removed = pendingTransactions.remove(at: idx)
        clearPendingNotification(for: removed.id)
        save()
        if allowUndo {
            let label = removed.type == .transfer
                ? t("Transfer", "轉帳")
                : (removed.subcategoryName.map { "\(removed.categoryName) • \($0)" } ?? removed.categoryName)
            presentUndo(
                message: t("Cleared \"\(label)\"", "已清除「\(label)」"),
                kind: .dismissedPending(removed, originalIndex: idx)
            )
        }
    }
    
    func clearAllPendingTransactions(allowUndo: Bool = true) {
        guard !pendingTransactions.isEmpty else { return }
        let snapshot = pendingTransactions
        for pending in snapshot {
            clearPendingNotification(for: pending.id)
        }
        pendingTransactions.removeAll()
        save()
        if allowUndo {
            presentUndo(
                message: t("Cleared \(snapshot.count) pending item(s)", "已清除 \(snapshot.count) 筆待確認紀錄"),
                kind: .clearedAllPending(snapshot)
            )
        }
    }
    
    // MARK: - Undo Toast Actions
    private func presentUndo(message: String, kind: UndoActionBanner.Kind) {
        undoDismissTask?.cancel()
        activeUndoBanner = UndoActionBanner(message: message, kind: kind)
        undoDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            self?.activeUndoBanner = nil
        }
    }
    
    func dismissUndoBanner() {
        undoDismissTask?.cancel()
        undoDismissTask = nil
        activeUndoBanner = nil
    }
    
    func performUndo() {
        guard let banner = activeUndoBanner else { return }
        dismissUndoBanner()
        
        switch banner.kind {
        case .deletedTransaction(let record):
            guard !transactions.contains(where: { $0.id == record.id }) else { return }
            insertTransactionSorted(record)
            applyBalanceImpact(for: record, reverse: false)
            save()
        case .dismissedPending(let record, let originalIndex):
            guard !pendingTransactions.contains(where: { $0.id == record.id }) else { return }
            let safeIndex = min(max(originalIndex, 0), pendingTransactions.count)
            pendingTransactions.insert(record, at: safeIndex)
            save()
        case .clearedAllPending(let items):
            let existingIds = Set(pendingTransactions.map { $0.id })
            let toRestore = items.filter { !existingIds.contains($0.id) }
            guard !toRestore.isEmpty else { return }
            pendingTransactions.append(contentsOf: toRestore)
            pendingTransactions.sort { $0.date > $1.date }
            save()
        }
    }
    
    func clearPendingNotification(for id: UUID) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let identifier = "pending-\(id.uuidString)"
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    // MARK: - Recurring Payments
    func addRecurringPayment(_ payment: RecurringPayment, processImmediately: Bool = true) {
        var newRule = payment
        newRule.amount = cleanDecimal(payment.amount)
        if newRule.ledgerId == nil {
            newRule.ledgerId = activeLedgerId
        }
        recurringPayments.append(newRule)
        save()
        if processImmediately {
            processDueRecurringPayments()
        }
    }
    
    func updateRecurringPayment(_ updated: RecurringPayment, processImmediately: Bool = true) {
        guard let idx = recurringPayments.firstIndex(where: { $0.id == updated.id }) else { return }
        var clean = updated
        clean.amount = cleanDecimal(updated.amount)
        recurringPayments[idx] = clean
        save()
        if processImmediately {
            processDueRecurringPayments()
        }
    }
    
    func deleteRecurringPayment(_ payment: RecurringPayment) {
        recurringPayments.removeAll { $0.id == payment.id }
        save()
    }
    
    func toggleRecurringPaymentActive(_ payment: RecurringPayment) {
        guard let idx = recurringPayments.firstIndex(where: { $0.id == payment.id }) else { return }
        recurringPayments[idx].isActive.toggle()
        save()
        if recurringPayments[idx].isActive {
            processDueRecurringPayments()
        }
    }
    
    func skipNextOccurrence(for payment: RecurringPayment) {
        guard let idx = recurringPayments.firstIndex(where: { $0.id == payment.id }) else { return }
        let cal = Calendar.current
        recurringPayments[idx].occurrenceIndex += 1
        let nextDate = recurringPayments[idx].frequency.nextDate(
            from: recurringPayments[idx].startDate,
            occurrenceIndex: recurringPayments[idx].occurrenceIndex,
            calendar: cal
        )
        recurringPayments[idx].nextDueDate = nextDate
        if let end = recurringPayments[idx].endDate,
           cal.startOfDay(for: nextDate) > cal.startOfDay(for: end) {
            recurringPayments[idx].isActive = false
        }
        save()
    }
    
    func triggerRecurringPaymentNow(_ payment: RecurringPayment) {
        guard let idx = recurringPayments.firstIndex(where: { $0.id == payment.id }) else { return }
        let rule = recurringPayments[idx]
        guard rule.amount > 0,
              accounts.contains(where: { $0.id == rule.accountId }) else { return }
        if rule.type == .transfer {
            guard let toId = rule.toAccountId,
                  toId != rule.accountId,
                  accounts.contains(where: { $0.id == toId }) else { return }
        }
        
        let cal = Calendar.current
        let now = Date()
        let txDate = (cal.startOfDay(for: rule.nextDueDate) <= cal.startOfDay(for: now)) ? rule.nextDueDate : now
        postRecurringOccurrence(for: rule, date: txDate, notify: false)
        
        recurringPayments[idx].lastProcessedDate = txDate
        recurringPayments[idx].occurrenceIndex += 1
        let nextDate = recurringPayments[idx].frequency.nextDate(
            from: recurringPayments[idx].startDate,
            occurrenceIndex: recurringPayments[idx].occurrenceIndex,
            calendar: cal
        )
        recurringPayments[idx].nextDueDate = nextDate
        if let end = recurringPayments[idx].endDate,
           cal.startOfDay(for: nextDate) > cal.startOfDay(for: end) {
            recurringPayments[idx].isActive = false
        }
        transactions.sort { $0.date > $1.date }
        save()
    }
    
    func processDueRecurringPayments(now: Date = Date()) {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        var didChange = false
        var autoPostedCount = 0
        var pendingPostedCount = 0
        var lastAutoSummary = ""
        
        for idx in recurringPayments.indices {
            var rule = recurringPayments[idx]
            guard rule.isActive, rule.amount > 0 else { continue }
            guard accounts.contains(where: { $0.id == rule.accountId }) else { continue }
            if rule.type == .transfer {
                guard let toId = rule.toAccountId,
                      toId != rule.accountId,
                      accounts.contains(where: { $0.id == toId }) else { continue }
            }
            
            var safety = 0
            while rule.isActive && safety < 120 {
                let dueDayStart = cal.startOfDay(for: rule.nextDueDate)
                if let end = rule.endDate, dueDayStart > cal.startOfDay(for: end) {
                    rule.isActive = false
                    didChange = true
                    break
                }
                if dueDayStart > todayStart {
                    break
                }
                
                let txDate = cal.isDate(rule.nextDueDate, inSameDayAs: now) ? now : rule.nextDueDate
                let summary = postRecurringOccurrence(for: rule, date: txDate, notify: !rule.autoPost && pendingPostedCount < 3)
                if rule.autoPost {
                    lastAutoSummary = summary
                    autoPostedCount += 1
                } else {
                    pendingPostedCount += 1
                }
                
                rule.lastProcessedDate = txDate
                rule.occurrenceIndex += 1
                let nextDate = rule.frequency.nextDate(
                    from: rule.startDate,
                    occurrenceIndex: rule.occurrenceIndex,
                    calendar: cal
                )
                rule.nextDueDate = nextDate
                if let end = rule.endDate,
                   cal.startOfDay(for: nextDate) > cal.startOfDay(for: end) {
                    rule.isActive = false
                }
                didChange = true
                safety += 1
            }
            
            recurringPayments[idx] = rule
        }
        
        if didChange {
            transactions.sort { $0.date > $1.date }
            save()
            if autoPostedCount > 0 && notifyOnAutoCapture {
                if autoPostedCount == 1 && !lastAutoSummary.isEmpty {
                    sendCaptureNotification(
                        title: t("Recurring Payment Processed", "已處理定期收支"),
                        body: lastAutoSummary
                    )
                } else {
                    sendCaptureNotification(
                        title: t("Recurring Payments Processed", "已處理定期收支"),
                        body: t("Processed \(autoPostedCount) scheduled recurring entries.", "已處理 \(autoPostedCount) 筆到期定期收支。")
                    )
                }
            }
        }
    }
    
    @discardableResult
    private func postRecurringOccurrence(for rule: RecurringPayment, date: Date, notify: Bool) -> String {
        let trimmedTitle = rule.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = rule.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let combinedNote: String = {
            if !trimmedTitle.isEmpty && !trimmedNote.isEmpty {
                return "\(trimmedTitle) • \(trimmedNote)"
            } else if !trimmedTitle.isEmpty {
                return trimmedTitle
            }
            return trimmedNote
        }()
        
        let record = TransactionRecord(
            type: rule.type,
            amount: cleanDecimal(rule.amount),
            date: date,
            categoryName: rule.type == .transfer ? t("Transfer", "轉帳") : rule.categoryName,
            subcategoryName: rule.type == .transfer ? nil : rule.subcategoryName,
            categoryIcon: rule.type == .transfer ? "arrow.left.arrow.right" : rule.categoryIcon,
            accountId: rule.accountId,
            toAccountId: rule.type == .transfer ? rule.toAccountId : nil,
            ledgerId: rule.ledgerId ?? activeLedgerId,
            note: combinedNote,
            recurringPaymentId: rule.id
        )
        
        if rule.autoPost {
            transactions.insert(record, at: 0)
            applyBalanceImpact(for: record, reverse: false)
        } else {
            pendingTransactions.insert(record, at: 0)
            if notify && notifyOnAutoCapture {
                sendPendingNotificationSync(for: record)
            }
        }
        
        let sign = (record.type == .income) ? "+" : (record.type == .transfer ? "⇄" : "-")
        let cur = accountCurrency(for: record.accountId)
        let label = trimmedTitle.isEmpty ? record.categoryName : trimmedTitle
        return "\(sign)\(cur) \(formatExactDecimal(record.amount)) • \(label) (\(accountName(for: record.accountId)))"
    }
    
    func monthlyRecurringEstimates() -> (expense: Double, income: Double) {
        var exp = 0.0
        var inc = 0.0
        for rule in activeLedgerRecurringPayments where rule.isActive {
            let monthly = rule.amount * rule.frequency.monthlyEquivalentFactor
            if rule.type == .expense {
                exp += monthly
            } else if rule.type == .income {
                inc += monthly
            }
        }
        let roundedExp = (exp * 100).rounded() / 100
        let roundedInc = (inc * 100).rounded() / 100
        return (cleanDecimal(roundedExp), cleanDecimal(roundedInc))
    }

    private func applyBalanceImpact(for record: TransactionRecord, reverse: Bool) {
            let sign: Double = reverse ? -1.0 : 1.0
            let delta = cleanDecimal(record.amount) * sign

            if let idx = accounts.firstIndex(where: { $0.id == record.accountId }) {
                switch record.type {
                case .expense:
                    accounts[idx].balance = exactAdd(accounts[idx].balance, -delta)
                case .income:
                    accounts[idx].balance = exactAdd(accounts[idx].balance, delta)
                case .transfer:
                    accounts[idx].balance = exactAdd(accounts[idx].balance, -delta)
                    if let toId = record.toAccountId, let toIdx = accounts.firstIndex(where: { $0.id == toId }) {
                        accounts[toIdx].balance = exactAdd(accounts[toIdx].balance, delta)
                    }
                }
            }
        }
    
    func transactions(for accountId: UUID) -> [TransactionRecord] {
        activeLedgerTransactions
            .filter { $0.accountId == accountId || $0.toAccountId == accountId }
            .sorted { $0.date > $1.date }
    }
    
    // MARK: - 1. Directional HK Transaction Type Detection (HSBC DDA defaults to Expense)
    func detectTransactionType(from text: String) -> TransactionType {
        let lower = text.lowercased()
        
        // Tier 1: Unambiguous Self-Transfer / Octopus Top-Up
        // NOTE: "透過直接付款授權" / "direct debit" removed here so standalone AlipayHK/HSBC DDA = Expense (-)
        if DetectionCache.transferKeywords.contains(where: { lower.contains($0) }) {
            return .transfer
        }
        
        // Tier 2: Strict Subject-Verb Directional Phrases
        if DetectionCache.strongExpensePhrases.contains(where: { lower.contains($0) }) {
            return .expense
        }
        
        if DetectionCache.strongIncomePhrases.contains(where: { lower.contains($0) }) {
            return .income
        }
        
        // Tier 3: Explicit "+" currency prefix
        if matchesRegex(DetectionCache.incomePlusPrefixRegex, in: lower) {
            return .income
        }
        
        // Tier 4: Secondary Keywords
        if DetectionCache.secondaryExpenseKeywords.contains(where: { lower.contains($0) }) {
            return .expense
        }
        
        if DetectionCache.secondaryIncomeKeywords.contains(where: { lower.contains($0) }) {
            return .income
        }
        if lower.contains("received") && !lower.contains("request") {
            return .income
        }
        
        return .expense
    }
    
    // MARK: - 1B. Non-Payment & Advertisement Notification Filtering
    func detectIgnoredNotificationReason(from fullText: String) -> String? {
        let lower = fullText.lowercased()
        
        // 1. Always ignore security, auth, statements, and non-charge card reads
        if DetectionCache.hardIgnoreKeywords.contains(where: { lower.contains($0) }) {
            return t("Ignored non-payment notification.", "已略過非付款通知。")
        }
        
        if isPromotionalNotification(fullText, lowercased: lower) {
            return t("Ignored promotional / advertisement notification.", "已略過推廣／廣告通知。")
        }
        
        return nil
    }
    
    func isPromotionalNotification(_ fullText: String) -> Bool {
        isPromotionalNotification(fullText, lowercased: fullText.lowercased())
    }
    
    private func isPromotionalNotification(_ fullText: String, lowercased lower: String) -> Bool {
        // Guard: If the alert contains unmistakable completed transaction wording
        // (e.g. a friend's PayMe note mentioning "優惠" or a real cashback credited alert),
        // do not misclassify it as an advertisement.
        if DetectionCache.completedTxSignals.contains(where: { lower.contains($0) }) {
            return false
        }
        
        // Tier 1: Unambiguous advertisement & marketing phrases
        if DetectionCache.strongPromoKeywords.contains(where: { lower.contains($0) }) {
            return true
        }
        
        // Tier 1B: Promotional regex patterns ("高達$6,888", "up to HK$500", "低至7折", "30% off", "可賺...獎賞")
        if DetectionCache.promoRegexes.contains(where: { matchesRegex($0, in: lower) }) {
            return true
        }
        
        // Tier 2: Multi-signal heuristic scoring for unseen ad formats (score >= 2 => Ad)
        var adScore = 0
        
        if DetectionCache.ctaSignals.contains(where: { lower.contains($0) }) {
            adScore += 1
        }
        
        if DetectionCache.conditionalRewardSignals.contains(where: { lower.contains($0) }) {
            adScore += 1
        }
        
        if lower.contains("%") || lower.contains("年利率") || matchesRegex(DetectionCache.discountFoldRegex, in: lower) {
            adScore += 1
        }
        
        if fullText.contains(where: { DetectionCache.promoEmojis.contains($0) }) {
            adScore += 1
        }
        
        if fullText.contains("!") || fullText.contains("！") {
            adScore += 1
        }
        
        return adScore >= 2
    }
    
    // MARK: - 2. Capture Notification (Smart Two-Way Merge + Non-Payment Filtering)
    @discardableResult
    func capturePaymentNotification(
        appName: String,
        title: String,
        subtitle: String = "",
        body: String,
        overrideAccountId: UUID? = nil,
        forcePending: Bool = true,
        sendSyncNotification: Bool = true,
        bypassIgnoreFilter: Bool = false
    ) -> String {
        let cleanApp = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSubtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let fullText = [cleanApp, cleanTitle, cleanSubtitle, cleanBody]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        
        guard !fullText.isEmpty else {
            return t("Empty notification text.", "通知內容為空。")
        }
        
        let lower = fullText.lowercased()
        if !bypassIgnoreFilter, let ignoreReason = detectIgnoredNotificationReason(from: fullText) {
            recordIgnoredNotification(
                appName: cleanApp,
                title: cleanTitle,
                subtitle: cleanSubtitle,
                body: cleanBody,
                reason: ignoreReason
            )
            return ignoreReason
        }
        
        let bodyWithoutBalance = stripBalanceText(from: cleanBody)
        
        let amount = parseAmount(from: cleanSubtitle)
            ?? parseAmount(from: bodyWithoutBalance)
            ?? parseAmount(from: cleanTitle)
        
        guard let rawAmount = amount, rawAmount > 0 else {
            return t("No payment amount found in notification.", "通知中找不到交易金額。")
        }
        let cleanAmt = cleanDecimal(rawAmount)
        
        let detectionText = [cleanTitle, cleanSubtitle, bodyWithoutBalance]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let txType = detectTransactionType(from: detectionText)
        
        let isWalletTopUp = lower.contains("增值") || lower.contains("auto-add value") || lower.contains("auto add value")
        let isBankDDA = lower.contains("直接付款授權") || lower.contains("direct debit")
        
        let matchedAccount: AccountItem? = {
            if let overrideId = overrideAccountId,
               let acc = account(for: overrideId) {
                return acc
            }
            return smartMatchAccount(
                appName: cleanApp,
                title: cleanTitle,
                subtitle: cleanSubtitle,
                body: bodyWithoutBalance
            )
        }()
        
        guard let primaryAcc = matchedAccount else {
            return t("No account available.", "找不到可用帳戶。")
        }
        
        let detailParts: [String] = {
            if !cleanSubtitle.isEmpty {
                return [cleanTitle, cleanSubtitle].filter { !$0.isEmpty }
            }
            return [cleanTitle, cleanBody].filter { !$0.isEmpty }
        }()
        var noteParts: [String] = []
        if !cleanApp.isEmpty {
            noteParts.append(cleanApp)
        }
        for part in detailParts {
            if let first = noteParts.first, part.caseInsensitiveCompare(first) == .orderedSame {
                continue
            }
            noteParts.append(part)
        }
        let detailOnly = detailParts.joined(separator: " • ")
        let displayDetail = noteParts.joined(separator: " • ")
        let shortNote = "Auto: \(displayDetail.prefix(70))"
        
        // Two-Way Smart Merge for Twin Top-Up Alerts (Wallet "增值" <-> HSBC "直接付款授權")
        let mergeWindow: TimeInterval = 300
        let octopusAcc = accounts.first(where: {
            $0.name.lowercased().contains("octopus") || $0.name.contains("八達通")
        })
        
        if isBankDDA {
            // Case 1: Wallet "增值" arrived FIRST as a pending Transfer -> merge HSBC source account into it
            if let existingIdx = pendingTransactions.firstIndex(where: {
                $0.type == .transfer && $0.amount == cleanAmt && abs($0.date.timeIntervalSinceNow) < mergeWindow
            }) {
                pendingTransactions[existingIdx].accountId = primaryAcc.id
                if !pendingTransactions[existingIdx].note.contains(detailOnly.prefix(12)) {
                    pendingTransactions[existingIdx].note += " | \(displayDetail.prefix(30))"
                }
                let merged = pendingTransactions.remove(at: existingIdx)
                pendingTransactions.insert(merged, at: 0)
                save()
                return t("Merged HSBC DDA into Octopus Top-Up transfer.", "已將銀行直接付款合併至八達通增值轉帳。")
            }
            if transactions.contains(where: {
                $0.type == .transfer && $0.amount == cleanAmt && abs($0.date.timeIntervalSinceNow) < mergeWindow
            }) {
                return t("Duplicate top-up already recorded.", "已略過重複的增值通知。")
            }
        } else if isWalletTopUp {
            // Case 2: HSBC DDA arrived FIRST as a pending Expense -> UPGRADE it to a Transfer (HSBC -> Octopus)
            if let existingIdx = pendingTransactions.firstIndex(where: {
                let isPriorDDA = $0.note.contains("直接付款授權") || $0.note.lowercased().contains("direct debit")
                return ($0.type == .transfer || isPriorDDA) && $0.amount == cleanAmt && abs($0.date.timeIntervalSinceNow) < mergeWindow
            }) {
                pendingTransactions[existingIdx].type = .transfer
                pendingTransactions[existingIdx].categoryName = t("Transfer", "轉帳")
                pendingTransactions[existingIdx].categoryIcon = "arrow.left.arrow.right"
                pendingTransactions[existingIdx].subcategoryName = nil
                if let oct = octopusAcc {
                    pendingTransactions[existingIdx].toAccountId = oct.id
                }
                if !pendingTransactions[existingIdx].note.contains(detailOnly.prefix(12)) {
                    pendingTransactions[existingIdx].note += " | \(displayDetail.prefix(30))"
                }
                let merged = pendingTransactions.remove(at: existingIdx)
                pendingTransactions.insert(merged, at: 0)
                save()
                return t("Upgraded HSBC DDA + Octopus alert into Transfer.", "已將銀行直接付款升級並合併為八達通增值轉帳。")
            }
            if transactions.contains(where: {
                $0.type == .transfer && $0.amount == cleanAmt && abs($0.date.timeIntervalSinceNow) < mergeWindow
            }) {
                return t("Duplicate top-up already recorded.", "已略過重複的增值通知。")
            }
        }
        
        // Determine From / To accounts for Transfers (e.g. Wallet "增值" arrived first)
        var fromAccountId = primaryAcc.id
        var toAccountId: UUID? = nil
        if txType == .transfer {
            toAccountId = octopusAcc?.id ?? primaryAcc.id
            fromAccountId = smartMatchAccount(
                appName: cleanApp,
                title: cleanTitle,
                subtitle: cleanSubtitle,
                body: bodyWithoutBalance,
                excluding: toAccountId
            )?.id ?? accounts.first(where: {
                $0.id != toAccountId && ($0.name.lowercased().contains("hsbc") || $0.name.lowercased().contains("bank") || $0.name.lowercased().contains("credit"))
            })?.id ?? accounts.first(where: { $0.id != toAccountId })?.id ?? primaryAcc.id
        }
        
        let classification = classifyNotification(
            fullText: fullText,
            detectionText: detectionText,
            amount: cleanAmt,
            accountId: fromAccountId,
            type: txType
        )
        
        if txType != .transfer, let overrideAccId = classification.overrideAccountId {
            fromAccountId = overrideAccId
        }
        let effectivePrimaryAcc = accounts.first(where: { $0.id == fromAccountId }) ?? primaryAcc
        
        let catName = classification.categoryName
        let catIcon = classification.categoryIcon
        let matchedSubcategory = classification.subcategoryName
        
        let matchedRuleAutoConfirm = (classification.matchedRule?.autoConfirm == true)
        let shouldAutoSave = matchedRuleAutoConfirm || (!forcePending && isAutoSaveCapturedPayments)
        
        // Standard deduplication within 8 seconds
        if let latest = pendingTransactions.first,
           latest.accountId == fromAccountId,
           latest.type == txType,
           latest.amount == cleanAmt,
           abs(latest.date.timeIntervalSinceNow) < 8 {
            return t("Duplicate pending payment skipped.", "已略過重複待確認通知。")
        }
        if shouldAutoSave,
           transactions.contains(where: {
               $0.accountId == fromAccountId &&
               $0.type == txType &&
               $0.amount == cleanAmt &&
               $0.note == shortNote &&
               abs($0.date.timeIntervalSinceNow) < 8
           }) {
            return t("Duplicate auto-confirmed payment skipped.", "已略過重複自動確認通知。")
        }
        
        let record = TransactionRecord(
            type: txType,
            amount: cleanAmt,
            date: Date(),
            categoryName: catName,
            subcategoryName: matchedSubcategory,
            categoryIcon: catIcon,
            accountId: fromAccountId,
            toAccountId: toAccountId,
            ledgerId: activeLedgerId,
            note: shortNote
        )
        
        let sign = (txType == .income) ? "+" : (txType == .transfer ? "⇄" : "-")
        let catWithSub = matchedSubcategory.map { "\(catName) • \($0)" } ?? catName
        let displayAccName = (txType == .transfer)
            ? "\(accountName(for: fromAccountId)) → \(accountName(for: toAccountId))"
            : effectivePrimaryAcc.name
        let summary = "\(sign)\(effectivePrimaryAcc.currency) \(formatExactDecimal(cleanAmt)) • \(catWithSub) (\(displayAccName))"
        
        if !shouldAutoSave {
            pendingTransactions.insert(record, at: 0)
            save()
            if sendSyncNotification && notifyOnAutoCapture {
                sendPendingNotificationSync(for: record)
            }
            return t("Added to Pending Area: ", "已加入主頁待確認區：") + summary
        } else {
            insertTransactionSorted(record)
            applyBalanceImpact(for: record, reverse: false)
            save()
            let notifTitle = matchedRuleAutoConfirm
                ? t("Auto-Confirmed by Rule", "已依規則自動確認入帳")
                : t("Auto-Recorded", "已自動記帳")
            if sendSyncNotification && notifyOnAutoCapture {
                sendCaptureNotification(title: notifTitle, body: summary)
            }
            return matchedRuleAutoConfirm
                ? t("Auto-Confirmed by Rule: ", "已依規則自動確認入帳：") + summary
                : summary
        }
    }

    // Strips "你的新餘額為HK$53.30" / "New balance is $53.30" so balances aren't parsed as spending
    private func stripBalanceText(from text: String) -> String {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return DetectionCache.balanceTextRegex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }
    
    // Strips P2P transfer memo clauses so a friend's note never hijacks account detection
    private func stripMemoText(from text: String) -> String {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return DetectionCache.memoTextRegex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }
    
    private func matchesRegex(_ regex: NSRegularExpression, in text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }
    
    // Fast zero-regex ASCII word-boundary check (e.g. "bus" matches "Bus: HK$4.3", not "minibus" or "business")
    private func containsWholeASCIIWord(_ lowerText: String, word lowerWord: String) -> Bool {
        let hay = Array(lowerText.unicodeScalars)
        let needle = Array(lowerWord.unicodeScalars)
        guard !needle.isEmpty, needle.count <= hay.count else { return false }
        
        func isASCIIAlnum(_ s: UnicodeScalar) -> Bool {
            (s.value >= 97 && s.value <= 122) || (s.value >= 48 && s.value <= 57)
        }
        
        let limit = hay.count - needle.count
        var i = 0
        while i <= limit {
            var matched = true
            for j in 0..<needle.count {
                if hay[i + j] != needle[j] {
                    matched = false
                    break
                }
            }
            if matched {
                let leftOK = (i == 0) || !isASCIIAlnum(hay[i - 1])
                let rightIdx = i + needle.count
                let rightOK = (rightIdx == hay.count) || !isASCIIAlnum(hay[rightIdx])
                if leftOK && rightOK {
                    return true
                }
            }
            i += 1
        }
        return false
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }
    
    private func sendCaptureNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
    // Shared builder for rich pending notifications (with Confirm & Decline actions)
    private func makePendingNotificationRequest(for record: TransactionRecord) -> UNNotificationRequest {
        NotificationManager.shared.registerCategories()
        
        let sign = (record.type == .income) ? "+" : (record.type == .transfer ? "⇄" : "-")
        let cur = accountCurrency(for: record.accountId)
        let amountStr = formatExactDecimal(record.amount)
        
        let typeLabel: String
        switch record.type {
        case .expense: typeLabel = t("Pending Expense", "待確認支出")
        case .income: typeLabel = t("Pending Income", "待確認收入")
        case .transfer: typeLabel = t("Pending Transfer", "待確認轉帳")
        }
        
        let accountLine: String
        if record.type == .transfer {
            accountLine = "\(accountName(for: record.accountId)) → \(accountName(for: record.toAccountId))"
        } else {
            let sub = record.subcategoryName.map { " (\($0))" } ?? ""
            accountLine = "\(accountName(for: record.accountId)) • \(record.categoryName)\(sub)"
        }
        
        let content = UNMutableNotificationContent()
        content.title = "\(typeLabel): \(sign)\(cur) \(amountStr)"
        content.subtitle = accountLine
        content.body = record.note.isEmpty
            ? t("Hold to Confirm / Decline, or tap to edit.", "長按直接確認／忽略，或點擊開啟編輯。")
            : "\(record.note)\n" + t("Hold to Confirm / Decline, or tap to edit.", "長按直接確認／忽略，或點擊開啟編輯。")
        content.sound = .default
        content.categoryIdentifier = NotificationManager.pendingCategoryID
        content.userInfo = ["pendingRecordId": record.id.uuidString]
        
        return UNNotificationRequest(
            identifier: "pending-\(record.id.uuidString)",
            content: content,
            trigger: nil
        )
    }
    
    func deliverPendingNotification(for record: TransactionRecord) async {
        guard notifyOnAutoCapture else { return }
        let request = makePendingNotificationRequest(for: record)
        try? await UNUserNotificationCenter.current().add(request)
    }
    
    func deliverAutoRecordedNotification(for record: TransactionRecord, autoConfirmedByRule: Bool = false) async {
        guard notifyOnAutoCapture else { return }
        let sign = (record.type == .income) ? "+" : (record.type == .transfer ? "⇄" : "-")
        let cur = accountCurrency(for: record.accountId)
        let catWithSub = record.subcategoryName.map { "\(record.categoryName) • \($0)" } ?? record.categoryName
        let displayAccName = (record.type == .transfer)
            ? "\(accountName(for: record.accountId)) → \(accountName(for: record.toAccountId))"
            : accountName(for: record.accountId)
        let summary = "\(sign)\(cur) \(formatExactDecimal(record.amount)) • \(catWithSub) (\(displayAccName))"
        
        let content = UNMutableNotificationContent()
        content.title = autoConfirmedByRule
            ? t("Auto-Confirmed by Rule", "已依規則自動確認入帳")
            : t("Auto-Recorded", "已自動記帳")
        content.body = record.note.isEmpty ? summary : "\(summary)\n\(record.note)"
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
    
    func sendPendingNotificationSync(for record: TransactionRecord) {
        guard notifyOnAutoCapture else { return }
        let request = makePendingNotificationRequest(for: record)
        UNUserNotificationCenter.current().add(request)
    }
    
    // MARK: - 3. Amount Parser (Strips Account Numbers & Dates; Never Grabs Bare Integers)
    func parseAmount(from text: String) -> Double? {
        var sanitized = text
        for regex in DetectionCache.noiseRegexes {
            let range = NSRange(sanitized.startIndex..<sanitized.endIndex, in: sanitized)
            sanitized = regex.stringByReplacingMatches(in: sanitized, range: range, withTemplate: " ")
        }
        
        // Require either a currency prefix, currency suffix, or an explicit decimal number (no bare integers!)
        let nsText = sanitized as NSString
        let range = NSRange(location: 0, length: nsText.length)
        for regex in DetectionCache.amountRegexes {
            if let match = regex.firstMatch(in: sanitized, range: range), match.numberOfRanges > 1 {
                let numStr = nsText.substring(with: match.range(at: 1)).replacingOccurrences(of: ",", with: "")
                if let val = Double(numStr), val > 0 {
                    return val
                }
            }
        }
        return nil
    }
    
    func detectCurrency(from text: String) -> String? {
        for entry in DetectionCache.currencyPatterns {
            if matchesRegex(entry.regex, in: text) {
                return entry.code
            }
        }
        return nil
    }
    
    private func extractCardEndingDigits(from text: String) -> Set<String> {
        var results: Set<String> = []
        let nsText = text as NSString
        let range = NSRange(location: 0, length: nsText.length)
        let matches = DetectionCache.cardEndingRegex.matches(in: text, range: range)
        for match in matches where match.numberOfRanges > 1 {
            let digits = nsText.substring(with: match.range(at: 1))
            if digits.count >= 2 && digits.count <= 4 {
                results.insert(digits)
            }
        }
        return results
    }
    
    private func stripDatesTimesAndAmounts(from text: String) -> String {
        var sanitized = text
        for regex in DetectionCache.noiseRegexes {
            let range = NSRange(sanitized.startIndex..<sanitized.endIndex, in: sanitized)
            sanitized = regex.stringByReplacingMatches(in: sanitized, range: range, withTemplate: " ")
        }
        for regex in DetectionCache.amountRegexes {
            let range = NSRange(sanitized.startIndex..<sanitized.endIndex, in: sanitized)
            sanitized = regex.stringByReplacingMatches(in: sanitized, range: range, withTemplate: " ")
        }
        return sanitized
    }
    
    private func collapseSpacesAndPunctuation(_ text: String) -> String {
        var scalars: [UnicodeScalar] = []
        scalars.reserveCapacity(text.unicodeScalars.count)
        for s in text.unicodeScalars {
            if !CharacterSet.whitespacesAndNewlines.contains(s) && !CharacterSet.punctuationCharacters.contains(s) {
                scalars.append(s)
            }
        }
        return String(String.UnicodeScalarView(scalars))
    }
    
    // MARK: - Smart Account Matcher (Field-Weighted, Card-Ending, Currency & Brand Aware)
    func smartMatchAccount(sourceHint: String, text: String) -> AccountItem? {
        smartMatchAccount(appName: "", title: sourceHint, subtitle: "", body: text, excluding: nil)
    }
    
    func smartMatchAccount(
        appName: String,
        title: String,
        subtitle: String = "",
        body: String,
        excluding excludedId: UUID? = nil
    ) -> AccountItem? {
        let candidates = (excludedId == nil) ? accounts : accounts.filter { $0.id != excludedId }
        guard !candidates.isEmpty else { return accounts.first }
        
        let bodyNoMemo = stripMemoText(from: body)
        let appLower = appName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let titleLower = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let subtitleLower = subtitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let bodyLower = bodyNoMemo.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        // Pre-compute sanitized & collapsed representations ONCE (not per account)
        let combinedRaw = [appLower, titleLower, subtitleLower, bodyLower].filter { !$0.isEmpty }.joined(separator: " ")
        let primaryRaw = [appLower, titleLower].filter { !$0.isEmpty }.joined(separator: " ")
        let primaryCompact = collapseSpacesAndPunctuation(primaryRaw)
        let subtitleCompact = collapseSpacesAndPunctuation(subtitleLower)
        let bodyCompact = collapseSpacesAndPunctuation(bodyLower)
        
        let sanitizedCombined = stripDatesTimesAndAmounts(from: combinedRaw)
        let sanitizedPrimary = stripDatesTimesAndAmounts(from: primaryRaw)
        let cardEndingDigits = extractCardEndingDigits(from: combinedRaw)
        let detectedCurrency = detectCurrency(from: [subtitleLower, bodyLower, titleLower].filter { !$0.isEmpty }.joined(separator: " "))
        
        func matchesToken(_ token: String, in text: String) -> Bool {
            let isPureASCII = token.unicodeScalars.allSatisfy {
                ($0.value >= 97 && $0.value <= 122) || ($0.value >= 48 && $0.value <= 57)
            }
            if isPureASCII && token.count <= 4 {
                return containsWholeASCIIWord(text, word: token)
            }
            return text.contains(token)
        }
        
        // Helper to score a keyword against app/title (highest), subtitle (medium), or body (low)
        func weightedMatchScore(for keyword: String, primaryWeight: Int, subtitleWeight: Int, bodyWeight: Int) -> Int {
            let compact = collapseSpacesAndPunctuation(keyword)
            let allowCompact = compact.count >= 5
            if matchesToken(keyword, in: primaryRaw) || (allowCompact && primaryCompact.contains(compact)) {
                return primaryWeight
            }
            if !subtitleLower.isEmpty && (matchesToken(keyword, in: subtitleLower) || (allowCompact && subtitleCompact.contains(compact))) {
                return subtitleWeight
            }
            if !bodyLower.isEmpty && (matchesToken(keyword, in: bodyLower) || (allowCompact && bodyCompact.contains(compact))) {
                return bodyWeight
            }
            return 0
        }
        
        var bestAccount: AccountItem? = nil
        var bestScore = 0
        var bestSpecificity = 0
        
        for acc in candidates {
            var score = 0
            let accLower = acc.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            guard !accLower.isEmpty else { continue }
            let accCompact = collapseSpacesAndPunctuation(accLower)
            
            // 1. Exact full account name match (field-weighted + specificity bonus for longer names like "HSBC Red")
            let nameLengthBonus = min(accCompact.count * 2, 24)
            let allowAccCompact = accCompact.count >= 5
            if !primaryRaw.isEmpty && (primaryRaw.contains(accLower) || (allowAccCompact && primaryCompact.contains(accCompact))) {
                score += 110 + nameLengthBonus
            } else if !subtitleLower.isEmpty && (subtitleLower.contains(accLower) || (allowAccCompact && subtitleCompact.contains(accCompact))) {
                score += 95 + nameLengthBonus
            } else if !bodyLower.isEmpty && (bodyLower.contains(accLower) || (allowAccCompact && bodyCompact.contains(accCompact))) {
                score += 75 + nameLengthBonus
            }
            
            // 2. Tokenized matching (distinguishing numeric card digits, distinctive brands, and generic words)
            let tokens = accLower
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { $0.count >= 2 }
            
            var distinctiveTotal = 0
            var distinctiveMatched = 0
            var hadStrongAccountMatch = (score > 0)
            
            for token in tokens {
                let isNumeric = token.allSatisfy { $0.isNumber }
                if isNumeric {
                    // Explicit card-ending match ("****1234", "ending in 1234", "尾數1234")
                    if cardEndingDigits.contains(token) {
                        score += 150
                        hadStrongAccountMatch = true
                    } else if token.count >= 3 && containsWholeASCIIWord(sanitizedPrimary, word: token) {
                        score += 115
                        hadStrongAccountMatch = true
                    } else if token.count >= 3 && containsWholeASCIIWord(sanitizedCombined, word: token) {
                        score += 95
                        hadStrongAccountMatch = true
                    }
                    continue
                }
                
                if DetectionCache.genericAccountStopWords.contains(token) {
                    // Only a tiny tie-breaker (never lets "銀包"/"Wallet" or "Cash" hijack a real bank alert)
                    if matchesToken(token, in: subtitleLower) || matchesToken(token, in: bodyLower) {
                        score += 4
                    }
                    continue
                }
                
                distinctiveTotal += 1
                let tokenScore = weightedMatchScore(for: token, primaryWeight: 42, subtitleWeight: 32, bodyWeight: 22)
                if tokenScore > 0 {
                    score += tokenScore
                    distinctiveMatched += 1
                    hadStrongAccountMatch = true
                }
            }
            
            // Token coverage bonus: rewards "HSBC" over "HSBC One" when notification only says "HSBC"
            if distinctiveTotal > 0 {
                if distinctiveMatched == distinctiveTotal {
                    score += 20
                } else if distinctiveMatched > 0 {
                    score += Int(10.0 * Double(distinctiveMatched) / Double(distinctiveTotal))
                }
            }
            
            // 3. Non-overlapping HK & international brand alias matching (field-weighted)
            var brandBonusBest = 0
            for group in DetectionCache.accountBrandGroups {
                guard group.accountKeywords.contains(where: { accLower.contains($0) }) else { continue }
                for kw in group.textKeywords {
                    let s = weightedMatchScore(for: kw, primaryWeight: 60, subtitleWeight: 45, bodyWeight: 30)
                    if s > brandBonusBest {
                        brandBonusBest = s
                    }
                }
            }
            if brandBonusBest > 0 {
                score += brandBonusBest
                hadStrongAccountMatch = true
            }
            
            // 4. Weak generic payment-rail tie-breakers (e.g. FPS / Direct Debit / Apple Pay)
            var weakHintApplied = false
            for hint in DetectionCache.weakAccountTypeHints {
                guard hint.accountKeywords.contains(where: { accLower.contains($0) }) else { continue }
                if hint.textKeywords.contains(where: { matchesToken($0, in: combinedRaw) }) {
                    score += 6
                    weakHintApplied = true
                    break
                }
            }
            
            // 5. Currency disambiguation (e.g. "HSBC AUD" vs "HSBC HKD" when alert says "A$45.00")
            if let detectedCur = detectedCurrency {
                if acc.currency.caseInsensitiveCompare(detectedCur) == .orderedSame {
                    if hadStrongAccountMatch || weakHintApplied {
                        score += 35
                    } else {
                        // Weak boost if no account name matched at all but currency is unique
                        score += 10
                    }
                } else if hadStrongAccountMatch {
                    score -= 15
                }
            }
            
            let specificity = accCompact.count
            if score > bestScore || (score == bestScore && score > 0 && specificity < bestSpecificity) {
                bestScore = score
                bestAccount = acc
                bestSpecificity = specificity
            }
        }
        
        return bestAccount ?? candidates.first ?? accounts.first
    }
    
    // MARK: - Shortcut Rules & Smart Category / Subcategory Matching
    func textMatchesKeyword(_ text: String, keyword: String) -> Bool {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let lowerText = text.lowercased()
        let lowerKey = trimmed.lowercased()
        
        // For short pure-ASCII alphanumeric keywords (e.g. "bus", "mtr", "car"), use word boundaries
        // so they don't falsely match inside words like "minibus", "business", or "card".
        let isPureASCIIAlnum = lowerKey.unicodeScalars.allSatisfy {
            ($0.value >= 97 && $0.value <= 122) || ($0.value >= 48 && $0.value <= 57)
        }
        if isPureASCIIAlnum && lowerKey.count <= 5 {
            return containsWholeASCIIWord(lowerText, word: lowerKey)
        }
        return lowerText.contains(lowerKey)
    }
    
    func matchesShortcutRule(
        _ rule: ShortcutRule,
        text: String,
        amount: Double,
        matchedAccountId: UUID?
    ) -> Bool {
        guard rule.isEnabled else { return false }
        
        let cleanKeywords = rule.keywords
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        
        let hasAmountCondition: Bool = {
            switch rule.amountMatchMode {
            case .any: return false
            case .exactList: return !rule.matchAmounts.isEmpty
            case .range: return rule.minAmount != nil || rule.maxAmount != nil
            }
        }()
        let hasAccountCondition = rule.accountFilterId != nil
        
        // Never allow an empty catch-all rule with zero conditions
        guard !cleanKeywords.isEmpty || hasAmountCondition || hasAccountCondition else {
            return false
        }
        
        if let filterAccountId = rule.accountFilterId, matchedAccountId != filterAccountId {
            return false
        }
        
        if !cleanKeywords.isEmpty {
            let matchesAnyKeyword = cleanKeywords.contains { textMatchesKeyword(text, keyword: $0) }
            if !matchesAnyKeyword {
                return false
            }
        }
        
        let cleanAmt = cleanDecimal(amount)
        switch rule.amountMatchMode {
        case .any:
            break
        case .exactList:
            guard !rule.matchAmounts.isEmpty else { return false }
            let matchesExact = rule.matchAmounts.contains { abs(cleanDecimal($0) - cleanAmt) < 0.0001 }
            if !matchesExact { return false }
        case .range:
            if let minA = rule.minAmount, cleanAmt + 0.0001 < cleanDecimal(minA) {
                return false
            }
            if let maxA = rule.maxAmount, cleanAmt - 0.0001 > cleanDecimal(maxA) {
                return false
            }
        }
        
        return true
    }
    
    func classifyNotification(
        fullText: String,
        detectionText: String,
        amount: Double,
        accountId: UUID?,
        type: TransactionType
    ) -> NotificationClassificationResult {
        if type == .transfer {
            return NotificationClassificationResult(
                category: nil,
                categoryName: t("Transfer", "轉帳"),
                categoryIcon: "arrow.left.arrow.right",
                subcategoryName: nil,
                overrideAccountId: nil,
                matchedRule: nil
            )
        }
        
        // 1. Evaluate user-configured Shortcut Rules in order (first match wins)
        if let rule = shortcutRules.first(where: {
            $0.targetType == type && matchesShortcutRule($0, text: fullText, amount: amount, matchedAccountId: accountId)
        }) {
            let matchedCat = categories.first(where: { $0.id == rule.targetCategoryId })
                ?? categories.first(where: {
                    $0.type == rule.targetType && ($0.nameEN == rule.targetCategoryName || $0.nameZH == rule.targetCategoryName)
                })
            let catName = matchedCat?.localizedName(language) ?? (rule.targetCategoryName.isEmpty ? t("Shopping", "購物") : rule.targetCategoryName)
            let catIcon = matchedCat?.icon ?? (type == .income ? "banknote.fill" : "cart.fill")
            
            var resolvedSub: String? = nil
            if let rawSub = rule.targetSubcategory?.trimmingCharacters(in: .whitespacesAndNewlines), !rawSub.isEmpty {
                if let existingSub = matchedCat?.subcategories.first(where: { $0.caseInsensitiveCompare(rawSub) == .orderedSame }) {
                    resolvedSub = existingSub
                } else {
                    resolvedSub = rawSub
                }
            }
            
            let validOverrideAcc = rule.targetAccountId.flatMap { accId in
                accounts.contains(where: { $0.id == accId }) ? accId : nil
            }
            
            return NotificationClassificationResult(
                category: matchedCat,
                categoryName: catName,
                categoryIcon: catIcon,
                subcategoryName: resolvedSub,
                overrideAccountId: validOverrideAcc,
                matchedRule: rule
            )
        }
        
        // 2. Fallback to dynamic category & user-subcategory wording detection
        let matchedCat = smartMatchCategory(merchantOrText: detectionText, type: type)
        let matchedSub = smartMatchSubcategory(merchantOrText: detectionText, category: matchedCat)
        let catName = matchedCat?.localizedName(language) ?? (type == .income ? t("Income", "收入") : t("Shopping", "購物"))
        let catIcon = matchedCat?.icon ?? (type == .income ? "banknote.fill" : "cart.fill")
        
        return NotificationClassificationResult(
            category: matchedCat,
            categoryName: catName,
            categoryIcon: catIcon,
            subcategoryName: matchedSub,
            overrideAccountId: nil,
            matchedRule: nil
        )
    }
    
    func smartMatchCategory(merchantOrText: String, type: TransactionType = .expense) -> CategoryItem? {
        let typedCategories = categories.filter { $0.type == type }
        
        // 1. Direct match against any user-created subcategory (longest match wins)
        var bestSubMatch: (category: CategoryItem, length: Int)? = nil
        for cat in typedCategories {
            for sub in cat.subcategories {
                let trimmed = sub.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, textMatchesKeyword(merchantOrText, keyword: trimmed) else { continue }
                if bestSubMatch == nil || trimmed.count > bestSubMatch!.length {
                    bestSubMatch = (cat, trimmed.count)
                }
            }
        }
        if let found = bestSubMatch?.category {
            return found
        }
        
        // 2. Direct match against user-created category names
        if let directCat = typedCategories.first(where: {
            textMatchesKeyword(merchantOrText, keyword: $0.nameEN) || textMatchesKeyword(merchantOrText, keyword: $0.nameZH)
        }) {
            return directCat
        }
        
        if type == .income {
            return typedCategories.first
        }
        
        // 3. Common HK transit & dining keyword fallbacks
        if DetectionCache.transportKeys.contains(where: { textMatchesKeyword(merchantOrText, keyword: $0) }) {
            return typedCategories.first(where: { $0.nameEN.lowercased().contains("transport") || $0.nameZH.contains("交通") }) ?? typedCategories.first
        }
        if DetectionCache.foodKeys.contains(where: { textMatchesKeyword(merchantOrText, keyword: $0) }) {
            return typedCategories.first(where: { $0.nameEN.lowercased().contains("food") || $0.nameZH.contains("餐飲") }) ?? typedCategories.first
        }
        return typedCategories.first(where: { $0.nameEN.lowercased().contains("shop") || $0.nameZH.contains("購物") }) ?? typedCategories.first
    }
    
    func smartMatchSubcategory(merchantOrText: String, category: CategoryItem?) -> String? {
        guard let cat = category, !cat.subcategories.isEmpty else { return nil }
        
        // Tier 1: Direct match against user-created subcategories (longest match wins so "minibus" beats "bus")
        let directMatches = cat.subcategories.compactMap { sub -> String? in
            let trimmed = sub.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, textMatchesKeyword(merchantOrText, keyword: trimmed) else { return nil }
            return sub
        }
        if let longestDirect = directMatches.max(by: { $0.count < $1.count }) {
            return longestDirect
        }
        
        // Tier 2: Bilingual / HK merchant & transit aliases mapped strictly to user's existing subcategories
        for group in DetectionCache.subcategoryAliasGroups {
            let textTriggered = group.textTriggers.contains { textMatchesKeyword(merchantOrText, keyword: $0) }
            let textExcluded = group.excludedText.contains { textMatchesKeyword(merchantOrText, keyword: $0) }
            guard textTriggered && !textExcluded else { continue }
            
            if let matchedSub = cat.subcategories.first(where: { sub in
                let hasKey = group.subKeys.contains { textMatchesKeyword(sub, keyword: $0) }
                let hasExcluded = group.excludedSubKeys.contains { textMatchesKeyword(sub, keyword: $0) }
                return hasKey && !hasExcluded
            }) {
                return matchedSub
            }
        }
        
        return nil
    }
    
    // MARK: - Ignored Notifications Log (Last 20)
    private func recordIgnoredNotification(
        appName: String,
        title: String,
        subtitle: String,
        body: String,
        reason: String
    ) {
        if let latest = ignoredNotifications.first,
           latest.appName == appName,
           latest.title == title,
           latest.subtitle == subtitle,
           latest.body == body,
           abs(latest.date.timeIntervalSinceNow) < 10 {
            return
        }
        let entry = IgnoredNotificationLog(
            date: Date(),
            appName: appName,
            title: title,
            subtitle: subtitle,
            body: body,
            reason: reason
        )
        ignoredNotifications.insert(entry, at: 0)
        if ignoredNotifications.count > Self.maxIgnoredLogCount {
            ignoredNotifications = Array(ignoredNotifications.prefix(Self.maxIgnoredLogCount))
        }
        save()
    }
    
    @discardableResult
    func logIgnoredNotification(_ entry: IgnoredNotificationLog) -> (message: String, succeeded: Bool) {
        let previousPendingIds = Set(pendingTransactions.map { $0.id })
        let previousTxIds = Set(transactions.map { $0.id })
        let result = capturePaymentNotification(
            appName: entry.appName,
            title: entry.title,
            subtitle: entry.subtitle,
            body: entry.body,
            forcePending: true,
            sendSyncNotification: false,
            bypassIgnoreFilter: true
        )
        let addedPending = pendingTransactions.contains(where: { !previousPendingIds.contains($0.id) })
        let addedTx = transactions.contains(where: { !previousTxIds.contains($0.id) })
        let merged = result.contains("Merged") || result.contains("Upgraded") || result.contains("合併") || result.contains("升級")
        let succeeded = addedPending || addedTx || merged
        if succeeded {
            ignoredNotifications.removeAll { $0.id == entry.id }
            save()
        }
        return (result, succeeded)
    }
    
    func removeIgnoredNotification(_ entry: IgnoredNotificationLog) {
        ignoredNotifications.removeAll { $0.id == entry.id }
        save()
    }
    
    func clearIgnoredNotifications() {
        guard !ignoredNotifications.isEmpty else { return }
        ignoredNotifications.removeAll()
        save()
    }
    
    // MARK: - Shortcut Rules CRUD
    func addShortcutRule(_ rule: ShortcutRule) {
        shortcutRules.append(rule)
        save()
    }
    
    func updateShortcutRule(_ updated: ShortcutRule) {
        if let idx = shortcutRules.firstIndex(where: { $0.id == updated.id }) {
            shortcutRules[idx] = updated
            save()
        }
    }
    
    func deleteShortcutRules(at offsets: IndexSet) {
        shortcutRules.remove(atOffsets: offsets)
        save()
    }
    
    func deleteShortcutRule(_ rule: ShortcutRule) {
        shortcutRules.removeAll { $0.id == rule.id }
        save()
    }
    
    func moveShortcutRules(from source: IndexSet, to destination: Int) {
        shortcutRules.move(fromOffsets: source, toOffset: destination)
        save()
    }
    
    func toggleShortcutRuleEnabled(_ rule: ShortcutRule) {
        if let idx = shortcutRules.firstIndex(where: { $0.id == rule.id }) {
            shortcutRules[idx].isEnabled.toggle()
            save()
        }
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
            var clean = updated
            if let map = clean.lastUsedAccountBySubcategory {
                let validSubs = Set(clean.subcategories)
                let validAccIds = Set(accounts.map { $0.id })
                let filtered = map.filter { validSubs.contains($0.key) && validAccIds.contains($0.value) }
                clean.lastUsedAccountBySubcategory = filtered.isEmpty ? nil : filtered
            }
            categories[idx] = clean
            save()
        }
    }
    
    func deleteCategory(_ item: CategoryItem) {
        categories.removeAll { $0.id == item.id }
        save()
    }
    
    func moveCategory(fromId: UUID, toId: UUID) {
        guard fromId != toId,
              let fromIdx = categories.firstIndex(where: { $0.id == fromId }),
              let toIdx = categories.firstIndex(where: { $0.id == toId }),
              categories[fromIdx].type == categories[toIdx].type else { return }
        let item = categories.remove(at: fromIdx)
        categories.insert(item, at: toIdx)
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
    
    func moveAccounts(from source: IndexSet, to destination: Int) {
        accounts.move(fromOffsets: source, toOffset: destination)
        save()
    }
    
    func account(for id: UUID?) -> AccountItem? {
        guard let id = id else { return nil }
        return accounts.first(where: { $0.id == id })
    }
    
    func accountName(for id: UUID?) -> String {
        account(for: id)?.name ?? "-"
    }
    
    func accountIcon(for id: UUID?) -> String {
        account(for: id)?.icon ?? "creditcard.fill"
    }
    
    func accountCurrency(for id: UUID?) -> String {
        account(for: id)?.currency ?? currency
    }
    
    func currencySymbol(for code: String) -> String {
        switch code {
        case "HKD": return "HK$"
        case "AUD": return "A$"
        case "USD": return "US$"
        case "TWD": return "NT$"
        case "CNY": return "¥"
        case "JPY": return "¥"
        case "EUR": return "€"
        case "GBP": return "£"
        default: return code + " "
        }
    }
    
    // MARK: - Exact Decimal Formatting (No Rounding, Cached Formatter)
    func formatExactDecimal(_ value: Double) -> String {
        DetectionCache.exactDecimalFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
    
    // MARK: - Full Backup Export / Import & CSV Export
    func createFullBackupData() -> Data? {
        let data = SavedAppData(
            categories: categories,
            accounts: accounts,
            transactions: transactions,
            pendingTransactions: pendingTransactions,
            recurringPayments: recurringPayments,
            shortcutRules: shortcutRules,
            ignoredNotifications: ignoredNotifications,
            ledgers: ledgers,
            activeLedgerId: activeLedgerId,
            language: language,
            theme: theme,
            currency: currency,
            monthlyBudget: monthlyBudget,
            isMonthlyBudgetEnabled: isMonthlyBudgetEnabled,
            isAutoSaveCapturedPayments: isAutoSaveCapturedPayments,
            notifyOnAutoCapture: notifyOnAutoCapture,
            customShortcutURL: customShortcutURL
        )
        return try? DetectionCache.jsonEncoder.encode(data)
    }
    
    func importFullBackup(from url: URL) throws {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        let rawData = try Data(contentsOf: url)
        let decoded = try DetectionCache.jsonDecoder.decode(SavedAppData.self, from: rawData)
        applyLoadedData(decoded)
        save()
        processDueRecurringPayments()
    }
    
    func exportCSV() -> String {
        var csv = "Date,Ledger,Type,Category,Subcategory,Account,ToAccount,Amount,Currency,Note\n"
        csv.reserveCapacity(transactions.count * 96)
        let accountLookup = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        let ledgerLookup = Dictionary(uniqueKeysWithValues: ledgers.map { ($0.id, $0.name) })
        let defaultLedgerName = ledgers.first?.name ?? "Personal"
        let df = DetectionCache.isoDateFormatter
        
        for tx in transactions {
            let sub = tx.subcategoryName ?? ""
            let acc = accountLookup[tx.accountId]
            let accName = acc?.name ?? "-"
            let cur = acc?.currency ?? currency
            let toAccName = tx.toAccountId.flatMap { accountLookup[$0]?.name } ?? "-"
            let ledgerName = tx.ledgerId.flatMap { ledgerLookup[$0] } ?? defaultLedgerName
            let escapedNote = tx.note.replacingOccurrences(of: "\"", with: "\"\"")
            csv.append("\(df.string(from: tx.date)),\(ledgerName),\(tx.type.rawValue),\(tx.categoryName),\(sub),\(accName),\(toAccName),\(formatExactDecimal(tx.amount)),\(cur),\"\(escapedNote)\"\n")
        }
        return csv
    }
    
    func resetAllData() {
        dismissUndoBanner()
        let fm = FileManager.default
        try? fm.removeItem(at: localDocsFileURL)
        try? fm.removeItem(at: rollingBackupFileURL)
        if let sharedURL = sharedGroupFileURL {
            try? fm.removeItem(at: sharedURL)
        }
        setupDefaultData()
        save()
    }
    
    // MARK: - Persistence (Dual-Write: App Group + App Documents/BudgetTrackerData.json)
    var localBackupExists: Bool {
        FileManager.default.fileExists(atPath: localDocsFileURL.path)
    }
    
    var localBackupModifiedDate: Date? {
        let attrs = try? FileManager.default.attributesOfItem(atPath: localDocsFileURL.path)
        return attrs?[.modificationDate] as? Date
    }
    
    func save() {
        guard let encoded = createFullBackupData() else { return }
        let fm = FileManager.default
        
        // Keep a rolling backup before overwriting local Documents file
        if fm.fileExists(atPath: localDocsFileURL.path) {
            let supportDir = rollingBackupFileURL.deletingLastPathComponent()
            try? fm.createDirectory(at: supportDir, withIntermediateDirectories: true)
            let tempBackupURL = supportDir.appendingPathComponent("BudgetTrackerData_backup.tmp")
            try? fm.removeItem(at: tempBackupURL)
            if (try? fm.copyItem(at: localDocsFileURL, to: tempBackupURL)) != nil {
                try? fm.removeItem(at: rollingBackupFileURL)
                try? fm.moveItem(at: tempBackupURL, to: rollingBackupFileURL)
            }
        }
        
        // 1. Write to App Sandbox Documents/BudgetTrackerData.json (extractable via Xcode Container & Files app)
        try? encoded.write(to: localDocsFileURL, options: .atomic)
        
        // 2. Write to Shared App Group container (for App Shortcuts)
        if let sharedURL = sharedGroupFileURL {
            try? encoded.write(to: sharedURL, options: .atomic)
        }
        
        lastSavedAt = Date()
    }
    
    @discardableResult
    func reloadFromLocalDocumentsFile() -> Bool {
        guard let localResult = decodeSavedData(at: localDocsFileURL) else {
            return false
        }
        applyLoadedData(localResult.data)
        if let sharedURL = sharedGroupFileURL,
           let encoded = createFullBackupData() {
            try? encoded.write(to: sharedURL, options: .atomic)
        }
        lastSavedAt = localResult.modifiedAt
        processDueRecurringPayments()
        return true
    }
    
    func load() {
        let fm = FileManager.default
        let localResult = decodeSavedData(at: localDocsFileURL)
        let sharedResult = sharedGroupFileURL.flatMap { decodeSavedData(at: $0) }
        
        var chosen: (data: SavedAppData, modifiedAt: Date)? = nil
        var needsMirrorToLocal = false
        var needsMirrorToShared = false
        
        if let local = localResult, let shared = sharedResult {
            let localCount = userRecordCount(in: local.data)
            let sharedCount = userRecordCount(in: shared.data)
            
            if sharedCount == 0 && localCount > 0 {
                // Restored local Documents/BudgetTrackerData.json (e.g., via Xcode Replace Container) over empty App Group shell
                chosen = local
                needsMirrorToShared = true
            } else if localCount == 0 && sharedCount > 0 {
                // Existing user data in App Group while local Documents file is empty
                chosen = shared
                needsMirrorToLocal = true
            } else if local.modifiedAt > shared.modifiedAt.addingTimeInterval(2) {
                // User dropped a newer BudgetTrackerData.json into Documents/ via Files app / Finder
                chosen = local
                needsMirrorToShared = true
            } else {
                chosen = shared
                if shared.modifiedAt > local.modifiedAt.addingTimeInterval(2) {
                    needsMirrorToLocal = true
                }
            }
        } else if let local = localResult {
            chosen = local
            needsMirrorToShared = (sharedGroupFileURL != nil)
        } else if let shared = sharedResult {
            chosen = shared
            needsMirrorToLocal = true
        } else if let backup = decodeSavedData(at: rollingBackupFileURL) {
            chosen = backup
            needsMirrorToLocal = true
            needsMirrorToShared = (sharedGroupFileURL != nil)
        }
        
        if let loaded = chosen {
            applyLoadedData(loaded.data)
            lastSavedAt = loaded.modifiedAt
            
            if let encoded = createFullBackupData() {
                if needsMirrorToLocal {
                    try? encoded.write(to: localDocsFileURL, options: .atomic)
                }
                if needsMirrorToShared, let sharedURL = sharedGroupFileURL {
                    try? encoded.write(to: sharedURL, options: .atomic)
                }
            }
            processDueRecurringPayments()
        } else {
            let hasExistingFile = fm.fileExists(atPath: localDocsFileURL.path)
                || (sharedGroupFileURL.map { fm.fileExists(atPath: $0.path) } ?? false)
            setupDefaultData()
            // Only initialize files on disk if no file existed yet (never overwrite an unreadable existing file)
            if !hasExistingFile {
                save()
            }
        }
    }
    
    private func decodeSavedData(at url: URL) -> (data: SavedAppData, modifiedAt: Date)? {
        guard let raw = try? Data(contentsOf: url),
              let decoded = try? DetectionCache.jsonDecoder.decode(SavedAppData.self, from: raw) else {
            return nil
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let modDate = (attrs?[.modificationDate] as? Date) ?? Date.distantPast
        return (decoded, modDate)
    }
    
    private func userRecordCount(in data: SavedAppData) -> Int {
        data.transactions.count
            + (data.pendingTransactions?.count ?? 0)
            + (data.recurringPayments?.count ?? 0)
            + (data.shortcutRules?.count ?? 0)
    }
    
    private func applyLoadedData(_ decoded: SavedAppData) {
        self.categories = decoded.categories
        self.accounts = decoded.accounts
        self.transactions = decoded.transactions
        self.pendingTransactions = decoded.pendingTransactions ?? []
        self.recurringPayments = decoded.recurringPayments ?? []
        self.shortcutRules = decoded.shortcutRules ?? []
        self.ignoredNotifications = Array((decoded.ignoredNotifications ?? []).prefix(Self.maxIgnoredLogCount))
        self.language = decoded.language
        self.theme = decoded.theme
        self.currency = decoded.currency
        self.monthlyBudget = decoded.monthlyBudget
        self.isMonthlyBudgetEnabled = decoded.isMonthlyBudgetEnabled ?? true
        self.isAutoSaveCapturedPayments = decoded.isAutoSaveCapturedPayments ?? false
        self.notifyOnAutoCapture = decoded.notifyOnAutoCapture ?? true
        self.customShortcutURL = decoded.customShortcutURL ?? ""
        
        if let savedLedgers = decoded.ledgers, !savedLedgers.isEmpty {
            self.ledgers = savedLedgers
            self.activeLedgerId = decoded.activeLedgerId ?? savedLedgers[0].id
        } else {
            setupDefaultLedgers()
        }
    }
    
    private func setupDefaultLedgers() {
        let personal = LedgerItem(name: "Personal", icon: "person.fill")
        let travel = LedgerItem(name: "Travel / Work", icon: "airplane")
        ledgers = [personal, travel]
        activeLedgerId = personal.id
    }
    
    private func setupDefaultData() {
        setupDefaultLedgers()
        categories = [
            CategoryItem(nameEN: "Food & Drink", nameZH: "餐飲", icon: "fork.knife", type: .expense, colorName: "orange", subcategories: ["早餐", "晏晝", "夜晚飯", "嘢飲", "甜品", "小食"]),
            CategoryItem(nameEN: "Transport", nameZH: "交通", icon: "tram.fill", type: .expense, colorName: "blue", subcategories: ["MTR", "Bus", "Taxi"]),
            CategoryItem(nameEN: "Health", nameZH: "醫療健康", icon: "heart.fill", type: .expense, colorName: "red"),
            CategoryItem(nameEN: "Tax", nameZH: "稅務", icon: "doc.text.fill", type: .expense, colorName: "purple"),
            CategoryItem(nameEN: "Shopping", nameZH: "購物", icon: "bag.fill", type: .expense, colorName: "pink"),
            CategoryItem(nameEN: "Bills", nameZH: "帳單", icon: "bolt.fill", type: .expense, colorName: "yellow"),
            CategoryItem(nameEN: "Salary", nameZH: "薪金", icon: "banknote.fill", type: .income, colorName: "green"),
            CategoryItem(nameEN: "Bonus", nameZH: "獎金", icon: "gift.fill", type: .income, colorName: "mint"),
            CategoryItem(nameEN: "Investment", nameZH: "投資", icon: "chart.line.uptrend.xyaxis", type: .income, colorName: "teal"),
            CategoryItem(nameEN: "Side Hustle", nameZH: "兼職", icon: "briefcase.fill", type: .income, colorName: "indigo")
        ]
        accounts = [
            AccountItem(name: "Octopus", icon: "wave.3.right.circle.fill", balance: 300, currency: "HKD"),
            AccountItem(name: "HSBC Bank", icon: "building.columns.fill", balance: 15000, currency: "HKD"),
            AccountItem(name: "PayMe", icon: "dollarsign.circle.fill", balance: 1000, currency: "HKD"),
            AccountItem(name: "AlipayHK", icon: "qrcode", balance: 800, currency: "HKD"),
            AccountItem(name: "Wallet (Cash)", icon: "wallet.pass.fill", balance: 1200, currency: "HKD"),
            AccountItem(name: "Credit Card", icon: "creditcard.fill", balance: 0, currency: "HKD")
        ]
        transactions = []
        pendingTransactions = []
        recurringPayments = []
        shortcutRules = []
        ignoredNotifications = []
    }
    
    func t(_ en: String, _ zh: String) -> String {
        language == .english ? en : zh
    }
}
// MARK: - Notification Manager (Works in Foreground, Background & Terminated States)
class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    
    static let pendingCategoryID = "PENDING_TRANSACTION_CATEGORY"
    static let confirmActionID = "CONFIRM_PENDING_ACTION"
    static let declineActionID = "DECLINE_PENDING_ACTION"
    
    func setup() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        registerCategories()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }
    
    func registerCategories() {
        let confirmAction = UNNotificationAction(
            identifier: Self.confirmActionID,
            title: "Confirm (確認入帳)",
            options: []
        )
        let declineAction = UNNotificationAction(
            identifier: Self.declineActionID,
            title: "Decline (忽略)",
            options: [.destructive]
        )
        let category = UNNotificationCategory(
            identifier: Self.pendingCategoryID,
            actions: [confirmAction, declineAction],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }
    
    // Show banner even while the app is open (great for testing!)
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
    
    // Handle Confirm / Decline button taps and wait until saved before calling completionHandler()
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        guard let idString = userInfo["pendingRecordId"] as? String,
              let recordId = UUID(uuidString: idString) else {
            completionHandler()
            return
        }
        
        DispatchQueue.main.async {
            let store = BudgetStore.shared
            store.load()
            if let pending = store.pendingTransactions.first(where: { $0.id == recordId }) {
                if response.actionIdentifier == Self.confirmActionID {
                    store.confirmPendingTransaction(pending)
                } else if response.actionIdentifier == Self.declineActionID {
                    store.dismissPendingTransaction(pending)
                }
            }
            // MUST be called AFTER confirm/dismiss finishes saving!
            completionHandler()
        }
    }
}

