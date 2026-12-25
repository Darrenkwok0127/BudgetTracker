import SwiftUI
import Charts

struct CategorySpendingData: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let color: Color
    let amount: Double
    let percentage: Double
}

struct DailySpendingData: Identifiable {
    let id = UUID()
    let day: Int
    let amount: Double
}

struct SpendingChartView: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) var dismiss
    
    @State private var currentMonth: Date
    @State private var chartType: TransactionType = .expense
    
    private let calendar = Calendar.current
    
    init(initialMonth: Date = Date()) {
        _currentMonth = State(initialValue: initialMonth)
    }
    
    var monthTransactions: [TransactionRecord] {
        store.activeLedgerTransactions.filter {
            $0.type == chartType &&
            calendar.isDate($0.date, equalTo: currentMonth, toGranularity: .month)
        }
    }
    
    var totalAmount: Double {
        monthTransactions.reduce(0) { $0 + $1.amount }
    }
    
    var categoryBreakdown: [CategorySpendingData] {
        let grouped = Dictionary(grouping: monthTransactions) { $0.categoryName }
        let total = max(totalAmount, 0.0001)
        
        return grouped.map { (catName, records) in
            let sum = records.reduce(0) { $0 + $1.amount }
            let matchedCat = store.categories.first(where: {
                $0.nameEN == catName || $0.nameZH == catName
            })
            let color = matchedCat?.displayColor ?? (chartType == .expense ? .orange : .green)
            let icon = records.first?.categoryIcon ?? matchedCat?.icon ?? "tag.fill"
            
            return CategorySpendingData(
                name: catName,
                icon: icon,
                color: color,
                amount: sum,
                percentage: (sum / total) * 100
            )
        }
        .sorted { $0.amount > $1.amount }
    }
    
    var dailyBreakdown: [DailySpendingData] {
        guard let range = calendar.range(of: .day, in: .month, for: currentMonth) else { return [] }
        let grouped = Dictionary(grouping: monthTransactions) {
            calendar.component(.day, from: $0.date)
        }
        return range.map { day in
            let sum = (grouped[day] ?? []).reduce(0) { $0 + $1.amount }
            return DailySpendingData(day: day, amount: sum)
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Month Switcher
                    HStack {
                        Button { changeMonth(-1) } label: {
                            Image(systemName: "chevron.left").padding(8)
                        }
                        Spacer()
                        Text(monthYearString(currentMonth)).font(.headline)
                        Spacer()
                        Button { changeMonth(1) } label: {
                            Image(systemName: "chevron.right").padding(8)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Expense / Income Toggle
                    Picker("", selection: $chartType) {
                        Text(store.t("Expense", "支出")).tag(TransactionType.expense)
                        Text(store.t("Income", "收入")).tag(TransactionType.income)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    if monthTransactions.isEmpty {
                        ContentUnavailableView(
                            store.t("No Data This Month", "本月暫無紀錄"),
                            systemImage: "chart.pie",
                            description: Text(store.t("Record some transactions to see your spending charts.", "新增收支紀錄後即可查看統計圖表。"))
                        )
                        .padding(.top, 40)
                    } else {
                        // 1. Category Donut Chart
                        VStack(alignment: .leading, spacing: 12) {
                            Text(store.t("By Category", "分類佔比"))
                                .font(.headline)
                            
                            ZStack {
                                Chart(categoryBreakdown) { item in
                                    SectorMark(
                                        angle: .value("Amount", item.amount),
                                        innerRadius: .ratio(0.62),
                                        angularInset: 2
                                    )
                                    .cornerRadius(6)
                                    .foregroundStyle(item.color)
                                }
                                .frame(height: 230)
                                
                                VStack(spacing: 4) {
                                    Text(chartType == .expense ? store.t("Total Spent", "總支出") : store.t("Total Income", "總收入"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(totalAmount))")
                                        .font(.title3.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                }
                                .frame(maxWidth: 120)
                            }
                        }
                        .padding()
                        .background(Color.cardBackground)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        
                        // 2. Daily Trend Bar Chart
                        VStack(alignment: .leading, spacing: 12) {
                            Text(store.t("Daily Trend", "每日趨勢"))
                                .font(.headline)
                            
                            Chart(dailyBreakdown) { item in
                                BarMark(
                                    x: .value(store.t("Day", "日"), item.day),
                                    y: .value(store.t("Amount", "金額"), item.amount)
                                )
                                .foregroundStyle(chartType == .expense ? Color.red.gradient : Color.green.gradient)
                                .cornerRadius(4)
                            }
                            .chartXAxis {
                                AxisMarks(values: .stride(by: 5)) { _ in
                                    AxisValueLabel()
                                }
                            }
                            .frame(height: 180)
                        }
                        .padding()
                        .background(Color.cardBackground)
                        .cornerRadius(16)
                        .padding(.horizontal)
                        
                        // 3. Ranked Category Breakdown
                        VStack(alignment: .leading, spacing: 12) {
                            Text(store.t("Breakdown", "分類排行"))
                                .font(.headline)
                            
                            ForEach(categoryBreakdown) { item in
                                VStack(spacing: 6) {
                                    HStack {
                                        Image(systemName: item.icon)
                                            .foregroundStyle(item.color)
                                            .frame(width: 24)
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text(String(format: "%.1f%%", item.percentage))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("\(store.currencySymbol(for: store.currency))\(store.formatExactDecimal(item.amount))")
                                            .font(.subheadline.bold())
                                    }
                                    
                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(Color.gray.opacity(0.2))
                                                .frame(height: 6)
                                            Capsule()
                                                .fill(item.color)
                                                .frame(width: max(geo.size.width * CGFloat(item.percentage / 100.0), 4), height: 6)
                                        }
                                    }
                                    .frame(height: 6)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .padding()
                        .background(Color.cardBackground)
                        .cornerRadius(16)
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle(store.t("Analytics", "收支統計"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Done", "完成")) { dismiss() }
                }
            }
        }
    }
    
    func changeMonth(_ delta: Int) {
        if let newDate = calendar.date(byAdding: .month, value: delta, to: currentMonth) {
            currentMonth = newDate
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
