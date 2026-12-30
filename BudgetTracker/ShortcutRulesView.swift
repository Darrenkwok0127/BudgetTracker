import SwiftUI

// MARK: - Shortcut Rules Management View
struct ShortcutRulesView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var showAddSheet = false
    @State private var editingRule: ShortcutRule? = nil
    
    var body: some View {
        List {
            Section {
                Text(store.t(
                    "Rules are checked from top to bottom. The first enabled matching rule decides the category and subcategory. If no rule matches, the shortcut automatically checks the notification wording against your subcategories (or leaves it empty).",
                    "規則會由上而下依序比對。第一個符合的啟用規則會決定分類與子分類；若無規則符合，捷徑會自動比對通知文字與你的子分類（若無相符則留空）。"
                ))
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            
            if store.shortcutRules.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(store.t("No Shortcut Rules", "暫無捷徑規則"), systemImage: "slider.horizontal.3")
                    } description: {
                        Text(store.t(
                            "Create rules like \"Bus / 巴士\" + \"$4.2, $4.9\" → Minibus subcategory.",
                            "可建立例如「巴士 / Bus」+ 金額「$4.2, $4.9」→ 自動歸類「小巴」的規則。"
                        ))
                    } actions: {
                        Button {
                            showAddSheet = true
                        } label: {
                            Text(store.t("Add Shortcut Rule", "新增捷徑規則"))
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 20)
                }
                .listRowBackground(Color.clear)
            } else {
                Section(store.t("Rules (Drag to Reorder Priority)", "規則列表（可拖曳調整優先順序）")) {
                    ForEach(store.shortcutRules) { rule in
                        ShortcutRuleRow(rule: rule) {
                            editingRule = rule
                        } onToggle: {
                            store.toggleShortcutRuleEnabled(rule)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                store.deleteShortcutRule(rule)
                            } label: {
                                Label(store.t("Delete", "刪除"), systemImage: "trash")
                            }
                        }
                    }
                    .onMove { from, to in
                        store.moveShortcutRules(from: from, to: to)
                    }
                    .onDelete { offsets in
                        store.deleteShortcutRules(at: offsets)
                    }
                }
            }
        }
        .navigationTitle(store.t("Shortcut Rules", "捷徑分類規則"))
        .iOSInlineTitle()
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !store.shortcutRules.isEmpty {
                    #if os(iOS)
                    EditButton()
                    #endif
                }
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddEditShortcutRuleSheet()
        }
        .sheet(item: $editingRule) { rule in
            AddEditShortcutRuleSheet(editingRule: rule)
        }
    }
}

// MARK: - Live Rule & Subcategory Matching Tester (Used in Auto-Record Setup)
struct ShortcutRuleTestSection: View {
    @EnvironmentObject var store: BudgetStore
    @State private var testText = "八達通 巴士：HK$4.2"
    
    var body: some View {
        Section(store.t("Test Rule & Subcategory Matching", "即時測試規則與子分類比對")) {
            TextField(store.t("Enter sample notification text...", "輸入測試通知內容..."), text: $testText)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    sampleChip("八達通．巴士：HK$4.20")
                    sampleChip("八達通．巴士：HK$4.30")
                    sampleChip("八達通．消費：HK$45.00")
                    sampleChip("八達通．鐵路：HK$4.40")
                }
                .padding(.vertical, 2)
            }
            
            if let ignoredReason = store.detectIgnoredNotificationReason(from: testText.trimmingCharacters(in: .whitespacesAndNewlines)) {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.slash.fill")
                        .foregroundStyle(.orange)
                    Text(ignoredReason)
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }
                .padding(.vertical, 4)
            } else if let preview = dryRunPreview(for: testText) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: preview.classification.categoryIcon)
                            .foregroundStyle(preview.categoryColor)
                        Text(preview.classification.categoryName)
                            .font(.subheadline.bold())
                        Text("•")
                            .foregroundStyle(.secondary)
                        if let sub = preview.classification.subcategoryName {
                            Text(sub)
                                .font(.subheadline.bold())
                                .foregroundStyle(.blue)
                        } else {
                            Text(store.t("None (null)", "無（留空）"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(preview.currency) \(store.formatExactDecimal(preview.amount))")
                            .font(.subheadline.bold())
                    }
                    
                    HStack(spacing: 6) {
                        Image(systemName: preview.classification.matchedRule != nil ? "bolt.badge.checkmark.fill" : "text.magnifyingglass")
                            .font(.caption)
                            .foregroundStyle(preview.classification.matchedRule != nil ? .green : .orange)
                        if let matchedRule = preview.classification.matchedRule {
                            Text(
                                store.t("Matched Rule: ", "符合規則：") +
                                displayRuleTitle(matchedRule) +
                                (matchedRule.autoConfirm ? store.t(" (Auto-Confirm)", "（自動確認）") : "")
                            )
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Text(store.t("Auto-matched from notification wording", "依通知字眼自動比對"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    HStack(spacing: 6) {
                        Image(systemName: "creditcard.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(store.t("Account: ", "偵測帳戶：") + preview.accountName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            } else {
                Text(store.t("Include a price (e.g. $4.2 or HK$4.2) in the text above to preview.", "請在上方文字加入金額（例如 $4.2 或 HK$4.2）以預覽結果。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    private func sampleChip(_ text: String) -> some View {
        Button {
            testText = text
        } label: {
            Text(text)
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(testText == text ? Color.accentColor.opacity(0.2) : Color.pillBackground)
                .foregroundStyle(testText == text ? Color.accentColor : Color.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
    
    private struct DryRunPreview {
        let amount: Double
        let currency: String
        let accountName: String
        let categoryColor: Color
        let classification: NotificationClassificationResult
    }
    
    private func dryRunPreview(for text: String) -> DryRunPreview? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let parsed = store.parseAmount(from: trimmed),
              parsed > 0 else { return nil }
        let cleanAmt = store.cleanDecimal(parsed)
        let txType = store.detectTransactionType(from: trimmed)
        let matchedAcc = store.smartMatchAccount(sourceHint: trimmed, text: trimmed)
        let result = store.classifyNotification(
            fullText: trimmed,
            detectionText: trimmed,
            amount: cleanAmt,
            accountId: matchedAcc?.id,
            type: txType
        )
        let finalAccId = result.overrideAccountId ?? matchedAcc?.id
        let cur = store.accountCurrency(for: finalAccId)
        let accName = store.accountName(for: finalAccId)
        let color = result.category?.displayColor ?? (txType == .income ? .green : .red)
        return DryRunPreview(amount: cleanAmt, currency: cur, accountName: accName, categoryColor: color, classification: result)
    }
    
    private func displayRuleTitle(_ rule: ShortcutRule) -> String {
        let trimmed = rule.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if !rule.keywords.isEmpty {
            return rule.keywords.joined(separator: " / ")
        }
        return rule.targetSubcategory ?? rule.targetCategoryName
    }
}

// MARK: - Rule Row
private struct ShortcutRuleRow: View {
    @EnvironmentObject var store: BudgetStore
    let rule: ShortcutRule
    let onTap: () -> Void
    let onToggle: () -> Void
    
    private var matchedCategory: CategoryItem? {
        store.categories.first(where: { $0.id == rule.targetCategoryId })
            ?? store.categories.first(where: {
                $0.type == rule.targetType && ($0.nameEN == rule.targetCategoryName || $0.nameZH == rule.targetCategoryName)
            })
    }
    
    private var titleText: String {
        let trimmed = rule.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if !rule.keywords.isEmpty { return rule.keywords.joined(separator: " / ") }
        return store.t("Price / Account Rule", "金額／帳戶規則")
    }
    
    private var conditionSummary: String {
        var parts: [String] = []
        if !rule.keywords.isEmpty {
            parts.append(store.t("Words: ", "關鍵字：") + rule.keywords.joined(separator: ", "))
        }
        switch rule.amountMatchMode {
        case .any:
            break
        case .exactList:
            if !rule.matchAmounts.isEmpty {
                let prices = rule.matchAmounts.map { "$\(store.formatExactDecimal($0))" }.joined(separator: ", ")
                parts.append(store.t("Price: ", "金額：") + prices)
            }
        case .range:
            let minStr = rule.minAmount.map { "$\(store.formatExactDecimal($0))" } ?? ""
            let maxStr = rule.maxAmount.map { "$\(store.formatExactDecimal($0))" } ?? ""
            if !minStr.isEmpty && !maxStr.isEmpty {
                parts.append(store.t("Price: ", "金額：") + "\(minStr) – \(maxStr)")
            } else if !minStr.isEmpty {
                parts.append(store.t("Price ≥ ", "金額 ≥ ") + minStr)
            } else if !maxStr.isEmpty {
                parts.append(store.t("Price ≤ ", "金額 ≤ ") + maxStr)
            }
        }
        if let filterId = rule.accountFilterId {
            parts.append(store.t("Account: ", "帳戶：") + store.accountName(for: filterId))
        }
        return parts.joined(separator: " • ")
    }
    
    private var targetSummary: String {
        let catName = matchedCategory?.localizedName(store.language) ?? rule.targetCategoryName
        if let sub = rule.targetSubcategory, !sub.isEmpty {
            return "→ \(catName) • \(sub)"
        }
        return "→ \(catName)"
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    Image(systemName: matchedCategory?.icon ?? (rule.targetType == .income ? "banknote.fill" : "tag.fill"))
                        .font(.title3)
                        .foregroundStyle(matchedCategory?.displayColor ?? .accentColor)
                        .frame(width: 34, height: 34)
                        .background((matchedCategory?.displayColor ?? .accentColor).opacity(0.15))
                        .clipShape(Circle())
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(titleText)
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        
                        if !conditionSummary.isEmpty {
                            Text(conditionSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                Text(targetSummary)
                                    .font(.caption.bold())
                                    .foregroundStyle(Color.accentColor)
                                    .lineLimit(1)
                                if rule.autoConfirm {
                                    autoConfirmBadge
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 3) {
                                Text(targetSummary)
                                    .font(.caption.bold())
                                    .foregroundStyle(Color.accentColor)
                                    .lineLimit(1)
                                if rule.autoConfirm {
                                    autoConfirmBadge
                                }
                            }
                        }
                    }
                    
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(rule.isEnabled ? 1.0 : 0.45)
            
            Toggle("", isOn: Binding(
                get: { rule.isEnabled },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
        }
    }
    
    private var autoConfirmBadge: some View {
        HStack(spacing: 2) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 8, weight: .bold))
            Text(store.t("Auto", "自動"))
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: true)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.green.opacity(0.14))
        .foregroundStyle(.green)
        .clipShape(Capsule())
    }
}

// MARK: - Add / Edit Shortcut Rule Sheet
struct AddEditShortcutRuleSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) private var dismiss
    
    let editingRule: ShortcutRule?
    
    @State private var name: String
    @State private var isEnabled: Bool
    @State private var keywords: [String]
    @State private var newKeywordText = ""
    
    @State private var amountMatchMode: ShortcutAmountMatchMode
    @State private var matchAmounts: [Double]
    @State private var newPriceText = ""
    @State private var minAmountText: String
    @State private var maxAmountText: String
    
    @State private var accountFilterId: UUID?
    @State private var targetType: TransactionType
    @State private var selectedCategoryId: UUID?
    @State private var selectedSubcategory: String
    @State private var targetAccountId: UUID?
    @State private var autoConfirm: Bool
    
    @State private var showSubcategoryEditor = false
    @State private var showDeleteConfirm = false
    
    init(editingRule: ShortcutRule? = nil, seedRule: ShortcutRule? = nil) {
        self.editingRule = editingRule
        let store = BudgetStore.shared
        
        if let rule = editingRule ?? seedRule {
            let resolvedCat = store.categories.first(where: { $0.id == rule.targetCategoryId })
                ?? store.categories.first(where: {
                    $0.type == rule.targetType && ($0.nameEN == rule.targetCategoryName || $0.nameZH == rule.targetCategoryName)
                })
                ?? store.categories.first(where: { $0.type == rule.targetType })
            
            _name = State(initialValue: rule.name)
            _isEnabled = State(initialValue: rule.isEnabled)
            _keywords = State(initialValue: rule.keywords)
            _amountMatchMode = State(initialValue: rule.amountMatchMode)
            _matchAmounts = State(initialValue: rule.matchAmounts)
            _minAmountText = State(initialValue: rule.minAmount.map { store.formatExactDecimal($0) } ?? "")
            _maxAmountText = State(initialValue: rule.maxAmount.map { store.formatExactDecimal($0) } ?? "")
            _accountFilterId = State(initialValue: rule.accountFilterId)
            _targetType = State(initialValue: rule.targetType)
            _selectedCategoryId = State(initialValue: resolvedCat?.id)
            _selectedSubcategory = State(initialValue: rule.targetSubcategory ?? "")
            _targetAccountId = State(initialValue: rule.targetAccountId)
            _autoConfirm = State(initialValue: rule.autoConfirm)
        } else {
            let defaultCat = store.categories.first(where: {
                $0.type == .expense && ($0.nameEN.lowercased().contains("transport") || $0.nameZH.contains("交通"))
            }) ?? store.categories.first(where: { $0.type == .expense })
            
            _name = State(initialValue: "")
            _isEnabled = State(initialValue: true)
            _keywords = State(initialValue: [])
            _amountMatchMode = State(initialValue: .exactList)
            _matchAmounts = State(initialValue: [])
            _minAmountText = State(initialValue: "")
            _maxAmountText = State(initialValue: "")
            _accountFilterId = State(initialValue: nil)
            _targetType = State(initialValue: .expense)
            _selectedCategoryId = State(initialValue: defaultCat?.id)
            _selectedSubcategory = State(initialValue: "")
            _targetAccountId = State(initialValue: nil)
            _autoConfirm = State(initialValue: false)
        }
    }
    
    private var matchingCategories: [CategoryItem] {
        store.categories.filter { $0.type == targetType }
    }
    
    private var activeCategory: CategoryItem? {
        matchingCategories.first(where: { $0.id == selectedCategoryId }) ?? matchingCategories.first
    }
    
    private var effectiveKeywords: [String] {
        let pending = parseKeywords(from: newKeywordText)
        var combined = keywords
        for kw in pending where !combined.contains(where: { $0.caseInsensitiveCompare(kw) == .orderedSame }) {
            combined.append(kw)
        }
        return combined
    }
    
    private var effectivePrices: [Double] {
        let pending = parsePrices(from: newPriceText)
        var combined = matchAmounts
        for p in pending where !combined.contains(where: { abs($0 - p) < 0.0001 }) {
            combined.append(p)
        }
        return combined
    }
    
    private var parsedMinAmount: Double? {
        let clean = minAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "$", with: "")
        guard !clean.isEmpty, let val = Double(clean), val >= 0 else { return nil }
        return store.cleanDecimal(val)
    }
    
    private var parsedMaxAmount: Double? {
        let clean = maxAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "$", with: "")
        guard !clean.isEmpty, let val = Double(clean), val >= 0 else { return nil }
        return store.cleanDecimal(val)
    }
    
    private var hasValidCondition: Bool {
        let hasKeywords = !effectiveKeywords.isEmpty
        let hasAmount: Bool = {
            switch amountMatchMode {
            case .any: return false
            case .exactList: return !effectivePrices.isEmpty
            case .range: return parsedMinAmount != nil || parsedMaxAmount != nil
            }
        }()
        return hasKeywords || hasAmount || accountFilterId != nil
    }
    
    private var canSave: Bool {
        hasValidCondition && activeCategory != nil
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(store.t("Rule Info", "規則基本資料")) {
                    TextField(store.t("Rule Name (Optional, e.g. Minibus)", "規則名稱（選填，例如：八達通小巴）"), text: $name)
                    Toggle(store.t("Enabled", "啟用此規則"), isOn: $isEnabled)
                }
                
                Section {
                    HStack {
                        TextField(store.t("Keywords (e.g. 巴士, Bus)", "關鍵字（例如：巴士, Bus）"), text: $newKeywordText)
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .autocorrectionDisabled()
                            .onSubmit { commitKeywords() }
                        
                        Button {
                            commitKeywords()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                        }
                        .disabled(parseKeywords(from: newKeywordText).isEmpty)
                    }
                    
                    if !keywords.isEmpty {
                        FlowLayout(spacing: 8) {
                            ForEach(keywords, id: \.self) { kw in
                                HStack(spacing: 4) {
                                    Text(kw)
                                        .font(.caption.bold())
                                    Button {
                                        keywords.removeAll { $0 == kw }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.accentColor.opacity(0.15))
                                .foregroundStyle(Color.accentColor)
                                .clipShape(Capsule())
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text(store.t("Notification Wording", "通知關鍵字條件"))
                } footer: {
                    Text(store.t(
                        "Matches if the notification contains ANY of these words (separate multiple words with commas). Leave empty to match by price or account only.",
                        "只要通知內容包含任一關鍵字即符合（可用逗號分隔多個字詞）。留空則僅依金額或帳戶比對。"
                    ))
                }
                
                Section {
                    Picker(store.t("Price Condition", "金額條件"), selection: $amountMatchMode) {
                        ForEach(ShortcutAmountMatchMode.allCases, id: \.self) { mode in
                            Text(mode.localizedTitle(store.language)).tag(mode)
                        }
                    }
                    
                    if amountMatchMode == .exactList {
                        HStack {
                            TextField(store.t("Prices (e.g. 4.2, 4.9)", "指定金額（例如：4.2, 4.9）"), text: $newPriceText)
                                #if os(iOS)
                                .keyboardType(.numbersAndPunctuation)
                                #endif
                                .onSubmit { commitPrices() }
                            
                            Button {
                                commitPrices()
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title3)
                            }
                            .disabled(parsePrices(from: newPriceText).isEmpty)
                        }
                        
                        if !matchAmounts.isEmpty {
                            FlowLayout(spacing: 8) {
                                ForEach(matchAmounts, id: \.self) { amt in
                                    HStack(spacing: 4) {
                                        Text("$\(store.formatExactDecimal(amt))")
                                            .font(.caption.bold())
                                        Button {
                                            matchAmounts.removeAll { abs($0 - amt) < 0.0001 }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.caption)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.orange.opacity(0.16))
                                    .foregroundStyle(.orange)
                                    .clipShape(Capsule())
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    } else if amountMatchMode == .range {
                        CalculatorAmountField(
                            text: $minAmountText,
                            placeholder: store.t("Optional", "選填"),
                            currencyLabel: store.currency,
                            leadingLabel: store.t("Min Amount", "最低金額"),
                            allowZeroOrNegative: true,
                            allowEmptyClear: true
                        )
                        CalculatorAmountField(
                            text: $maxAmountText,
                            placeholder: store.t("Optional", "選填"),
                            currencyLabel: store.currency,
                            leadingLabel: store.t("Max Amount", "最高金額"),
                            allowZeroOrNegative: true,
                            allowEmptyClear: true
                        )
                    }
                    
                    Picker(store.t("Source Account Filter", "限定通知帳戶"), selection: $accountFilterId) {
                        Text(store.t("Any Account", "不限帳戶")).tag(UUID?.none)
                        ForEach(store.accounts) { acc in
                            Text(acc.name).tag(Optional(acc.id))
                        }
                    }
                } header: {
                    Text(store.t("Price & Account Conditions", "金額與帳戶條件"))
                } footer: {
                    if amountMatchMode == .exactList {
                        Text(store.t(
                            "Enter one or more specific prices separated by commas (e.g. 4.2, 4.9). Matches if the transaction equals any listed price.",
                            "輸入一個或多個指定金額（以逗號分隔，例如 4.2, 4.9）。交易金額符合其中任一即套用。"
                        ))
                    }
                }
                
                Section(store.t("Assign Classification", "符合時自動套用")) {
                    Picker(store.t("Type", "交易類型"), selection: $targetType) {
                        Text(store.t("Expense", "支出")).tag(TransactionType.expense)
                        Text(store.t("Income", "收入")).tag(TransactionType.income)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: targetType) { _, newType in
                        let firstCat = store.categories.first(where: { $0.type == newType })
                        selectedCategoryId = firstCat?.id
                        selectedSubcategory = ""
                    }
                    
                    Picker(store.t("Category", "分類"), selection: $selectedCategoryId) {
                        ForEach(matchingCategories) { cat in
                            Label(cat.localizedName(store.language), systemImage: cat.icon)
                                .tag(Optional(cat.id))
                        }
                    }
                    .onChange(of: selectedCategoryId) { _, _ in
                        if let subs = activeCategory?.subcategories,
                           !subs.contains(selectedSubcategory) {
                            selectedSubcategory = ""
                        }
                    }
                    
                    if let cat = activeCategory {
                        if !cat.subcategories.isEmpty {
                            Picker(store.t("Subcategory", "子分類"), selection: $selectedSubcategory) {
                                Text(store.t("None (null)", "無（留空）")).tag("")
                                ForEach(cat.subcategories, id: \.self) { sub in
                                    Text(sub).tag(sub)
                                }
                            }
                        } else {
                            HStack {
                                Text(store.t("Subcategory", "子分類"))
                                Spacer()
                                Text(store.t("No subcategories yet", "此分類尚無子分類"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        Button {
                            showSubcategoryEditor = true
                        } label: {
                            Label(
                                store.t("Manage Subcategories for \(cat.localizedName(store.language))", "管理「\(cat.localizedName(store.language))」的子分類"),
                                systemImage: "folder.badge.gearshape"
                            )
                            .font(.subheadline)
                        }
                    }
                    
                    Picker(store.t("Override Account", "指定記帳帳戶"), selection: $targetAccountId) {
                        Text(store.t("Auto-Detect (Default)", "自動偵測（預設）")).tag(UUID?.none)
                        ForEach(store.accounts) { acc in
                            Text("\(acc.name) (\(acc.currency))").tag(Optional(acc.id))
                        }
                    }
                }
                
                Section {
                    Toggle(isOn: $autoConfirm) {
                        Label(store.t("Auto-Confirm (Skip Pending)", "自動確認（跳過待確認區）"), systemImage: "bolt.fill")
                    }
                } footer: {
                    Text(store.t(
                        "When enabled, notifications matching this rule are saved straight into your transactions and update your balance immediately—even if global auto-save is turned off.",
                        "啟用後，符合此規則的通知會直接儲存至收支明細並即時更新餘額，即使全域自動入帳為關閉狀態。"
                    ))
                }
                
                if let editingRule = editingRule {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label(store.t("Delete Rule", "刪除此規則"), systemImage: "trash")
                        }
                        .confirmationDialog(
                            store.t("Delete this shortcut rule?", "確定刪除此捷徑規則？"),
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible
                        ) {
                            Button(store.t("Delete", "刪除"), role: .destructive) {
                                store.deleteShortcutRule(editingRule)
                                dismiss()
                            }
                            Button(store.t("Cancel", "取消"), role: .cancel) {}
                        }
                    }
                }
            }
            .navigationTitle(
                editingRule == nil
                    ? store.t("New Shortcut Rule", "新增捷徑規則")
                    : store.t("Edit Shortcut Rule", "編輯捷徑規則")
            )
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Save", "儲存")) {
                        saveRule()
                    }
                    .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showSubcategoryEditor) {
                if let cat = activeCategory {
                    SubcategorySettingsSheet(category: cat)
                }
            }
        }
    }
    
    private func parseKeywords(from raw: String) -> [String] {
        raw.replacingOccurrences(of: "，", with: ",")
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
    
    private func parsePrices(from raw: String) -> [Double] {
        let normalized = raw
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "HK$", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "HKD", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "A$", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "$", with: "")
        
        return normalized
            .components(separatedBy: ",")
            .compactMap { token -> Double? in
                let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, let val = Double(trimmed), val > 0 else { return nil }
                return store.cleanDecimal(val)
            }
    }
    
    private func commitKeywords() {
        let added = parseKeywords(from: newKeywordText)
        for kw in added where !keywords.contains(where: { $0.caseInsensitiveCompare(kw) == .orderedSame }) {
            keywords.append(kw)
        }
        newKeywordText = ""
    }
    
    private func commitPrices() {
        let added = parsePrices(from: newPriceText)
        for price in added where !matchAmounts.contains(where: { abs($0 - price) < 0.0001 }) {
            matchAmounts.append(price)
        }
        newPriceText = ""
    }
    
    private func saveRule() {
        guard let cat = activeCategory else { return }
        let finalKeywords = effectiveKeywords
        let finalPrices = (amountMatchMode == .exactList) ? effectivePrices : []
        let finalMin = (amountMatchMode == .range) ? parsedMinAmount : nil
        let finalMax = (amountMatchMode == .range) ? parsedMaxAmount : nil
        let cleanSub = selectedSubcategory.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let rule = ShortcutRule(
            id: editingRule?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            isEnabled: isEnabled,
            keywords: finalKeywords,
            amountMatchMode: amountMatchMode,
            matchAmounts: finalPrices,
            minAmount: finalMin,
            maxAmount: finalMax,
            accountFilterId: accountFilterId,
            targetType: targetType,
            targetCategoryId: cat.id,
            targetCategoryName: cat.localizedName(store.language),
            targetSubcategory: cleanSub.isEmpty ? nil : cleanSub,
            targetAccountId: targetAccountId,
            autoConfirm: autoConfirm
        )
        
        if editingRule != nil {
            store.updateShortcutRule(rule)
        } else {
            store.addShortcutRule(rule)
        }
        dismiss()
    }
}

// MARK: - Recently Ignored Notifications Log (Last 20)
struct IgnoredNotificationsLogView: View {
    @EnvironmentObject var store: BudgetStore
    @State private var statusMessage: String? = nil
    @State private var statusSucceeded = false
    @State private var showClearConfirm = false
    
    var body: some View {
        List {
            if let statusMessage = statusMessage {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: statusSucceeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(statusSucceeded ? .green : .orange)
                        Text(statusMessage)
                            .font(.caption.bold())
                            .foregroundStyle(statusSucceeded ? .green : .orange)
                    }
                }
            }
            
            if store.ignoredNotifications.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(store.t("No Ignored Notifications", "暫無已略過通知"), systemImage: "checkmark.shield")
                    } description: {
                        Text(store.t(
                            "The last 20 notifications skipped by the ad/non-payment filter will appear here so you can log any real transaction with one tap.",
                            "最近 20 則被廣告或非付款過濾器略過的通知會顯示於此，方便你一鍵補回真實交易。"
                        ))
                    }
                    .padding(.vertical, 20)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(store.ignoredNotifications) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(entry.appName.isEmpty ? store.t("Notification", "通知") : entry.appName)
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            
                            Text(entry.displayText)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .lineLimit(4)
                            
                            HStack(spacing: 8) {
                                Text(entry.reason)
                                    .font(.system(size: 10, weight: .semibold))
                                    .lineLimit(2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.15))
                                    .foregroundStyle(.orange)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                
                                Spacer()
                                
                                Button {
                                    let outcome = store.logIgnoredNotification(entry)
                                    statusMessage = outcome.message
                                    statusSucceeded = outcome.succeeded
                                } label: {
                                    HStack(spacing: 3) {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(store.t("Log Anyway", "強制記帳"))
                                            .font(.system(size: 11, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    .fixedSize(horizontal: true, vertical: true)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundStyle(Color.accentColor)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 3)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                store.removeIgnoredNotification(entry)
                            } label: {
                                Label(store.t("Delete", "刪除"), systemImage: "trash")
                            }
                        }
                    }
                } footer: {
                    Text(store.t(
                        "Only the most recent 20 skipped notifications are kept. Tapping \"Log Anyway\" bypasses the filter and sends the alert to your Pending Area (or auto-confirms if a matching rule enables it).",
                        "僅保留最近 20 則已略過的通知。點擊「強制記帳」會略過過濾器並送入待確認區（若符合已啟用自動確認的規則則會直接入帳）。"
                    ))
                }
            }
        }
        .navigationTitle(store.t("Ignored Notifications", "已略過通知紀錄"))
        .iOSInlineTitle()
        .toolbar {
            if !store.ignoredNotifications.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button(store.t("Clear Log", "清除紀錄"), role: .destructive) {
                        showClearConfirm = true
                    }
                }
            }
        }
        .confirmationDialog(
            store.t("Clear all ignored notification logs?", "確定清除所有已略過通知紀錄？"),
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button(store.t("Clear Log", "清除紀錄"), role: .destructive) {
                store.clearIgnoredNotifications()
                statusMessage = nil
            }
            Button(store.t("Cancel", "取消"), role: .cancel) {}
        }
    }
}
