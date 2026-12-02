import WidgetKit
import SwiftUI

// MARK: - Shared App Group ID (Must match ModelsAndStore.swift & Xcode Capabilities)
private let widgetAppGroupID = "group.com.mybudgettracker.shared"

// MARK: - Lightweight Read-Only Models for Widget
private struct WidgetLedgerItem: Codable {
    var id: UUID
    var name: String
}

private struct WidgetTransactionRecord: Codable {
    var type: String // "expense", "income", "transfer"
    var amount: Double
    var date: Date
    var ledgerId: UUID?
}

private struct WidgetSavedAppData: Codable {
    var transactions: [WidgetTransactionRecord]
    var ledgers: [WidgetLedgerItem]?
    var activeLedgerId: UUID?
    var language: String? // "en" or "zh-Hant"
    var currency: String?
}

// MARK: - Widget Timeline Entry
struct DayTotals {
    var income: Double = 0
    var expense: Double = 0
}

struct CalendarWidgetEntry: TimelineEntry {
    let date: Date
    let monthIncome: Double
    let monthExpense: Double
    let currency: String
    let isChinese: Bool
    let ledgerName: String
    let dailyTotals: [Int: DayTotals]
}

// MARK: - Timeline Provider
struct CalendarWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarWidgetEntry {
        sampleEntry()
    }
    
    func getSnapshot(in context: Context, completion: @escaping (CalendarWidgetEntry) -> Void) {
        completion(context.isPreview ? sampleEntry() : loadCurrentEntry())
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarWidgetEntry>) -> Void) {
        let entry = loadCurrentEntry()
        // Automatically refresh at midnight for the new day
        let cal = Calendar.current
        let nextMidnight = cal.nextDate(after: Date(), matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
            ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }
    
    private func loadCurrentEntry() -> CalendarWidgetEntry {
        let now = Date()
        let cal = Calendar.current
        
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: widgetAppGroupID) else {
            return emptyEntry(date: now)
        }
        let fileURL = container.appendingPathComponent("BudgetTrackerData.json")
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(WidgetSavedAppData.self, from: data) else {
            return emptyEntry(date: now)
        }
        
        let isZH = (decoded.language == "zh-Hant")
        let currency = decoded.currency ?? "HKD"
        let defaultLedgerId = decoded.ledgers?.first?.id
        let activeId = decoded.activeLedgerId ?? defaultLedgerId
        let ledgerName = decoded.ledgers?.first(where: { $0.id == activeId })?.name ?? (isZH ? "個人" : "Personal")
        
        let monthTxs = decoded.transactions.filter { tx in
            let txLedger = tx.ledgerId ?? defaultLedgerId
            let matchesLedger = (activeId == nil) || (txLedger == activeId)
            return matchesLedger && cal.isDate(tx.date, equalTo: now, toGranularity: .month)
        }
        
        var daily: [Int: DayTotals] = [:]
        var totalInc: Double = 0
        var totalExp: Double = 0
        
        for tx in monthTxs {
            let day = cal.component(.day, from: tx.date)
            var current = daily[day] ?? DayTotals()
            if tx.type == "income" {
                current.income += tx.amount
                totalInc += tx.amount
            } else if tx.type == "expense" {
                current.expense += tx.amount
                totalExp += tx.amount
            }
            daily[day] = current
        }
        
        return CalendarWidgetEntry(
            date: now,
            monthIncome: totalInc,
            monthExpense: totalExp,
            currency: currency,
            isChinese: isZH,
            ledgerName: ledgerName,
            dailyTotals: daily
        )
    }
    
    private func emptyEntry(date: Date) -> CalendarWidgetEntry {
        CalendarWidgetEntry(date: date, monthIncome: 0, monthExpense: 0, currency: "HKD", isChinese: false, ledgerName: "Personal", dailyTotals: [:])
    }
    
    private func sampleEntry() -> CalendarWidgetEntry {
        CalendarWidgetEntry(
            date: Date(),
            monthIncome: 18500,
            monthExpense: 4230.5,
            currency: "HKD",
            isChinese: false,
            ledgerName: "Personal",
            dailyTotals: [
                2: DayTotals(income: 200, expense: 46),
                5: DayTotals(income: 0, expense: 128.5),
                10: DayTotals(income: 18300, expense: 3.4)
            ]
        )
    }
}

// MARK: - Widget View (Supports Large Full Calendar & Medium Weekly Strip)
struct BudgetCalendarWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: CalendarWidgetEntry
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
    
    var body: some View {
        VStack(spacing: 6) {
            // Header: Month + Ledger Badge
            HStack {
                Text(monthYearString(entry.date))
                    .font(.subheadline.bold())
                Spacer()
                Text(entry.ledgerName)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())
            }
            
            // Weekday Headers
            HStack(spacing: 2) {
                ForEach(entry.isChinese ? ["日", "一", "二", "三", "四", "五", "六"] : ["S", "M", "T", "W", "T", "F", "S"], id: \.self) { wd in
                    Text(wd)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // Calendar Grid (Full Month for Large, Current Week for Medium)
            let dates = (family == .systemLarge) ? daysInCurrentMonth() : daysInCurrentWeek()
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(dates.enumerated()), id: \.offset) { _, date in
                    if let date = date {
                        let dayNum = calendar.component(.day, from: date)
                        let isCurrentMonth = calendar.isDate(date, equalTo: entry.date, toGranularity: .month)
                        let totals = isCurrentMonth ? entry.dailyTotals[dayNum] : nil
                        let isToday = calendar.isDateInToday(date)
                        
                        VStack(spacing: 0.5) {
                            Text("\(dayNum)")
                                .font(.system(size: 10, weight: isToday ? .heavy : .semibold))
                                .foregroundStyle(isToday ? Color.accentColor : (isCurrentMonth ? Color.primary : Color.secondary.opacity(0.4)))
                            
                            if let inc = totals?.income, inc > 0 {
                                Text("+\(formatExact(inc))")
                                    .font(.system(size: 7, weight: .medium))
                                    .foregroundStyle(.green)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.45)
                            }
                            if let exp = totals?.expense, exp > 0 {
                                Text("-\(formatExact(exp))")
                                    .font(.system(size: 7, weight: .medium))
                                    .foregroundStyle(.red)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.45)
                            }
                        }
                        .frame(height: family == .systemLarge ? 32 : 38, alignment: .top)
                        .frame(maxWidth: .infinity)
                        .background(isToday ? Color.accentColor.opacity(0.15) : Color.clear)
                        .cornerRadius(5)
                    } else {
                        Color.clear.frame(height: 32)
                    }
                }
            }
            
            Spacer(minLength: 2)
            Divider()
            
            // Bottom Summary Bar: Income | Expense | Balance
            HStack(spacing: 4) {
                summaryItem(
                    title: entry.isChinese ? "收入" : "Income",
                    value: "+\(formatExact(entry.monthIncome))",
                    color: .green
                )
                Divider().frame(height: 22)
                summaryItem(
                    title: entry.isChinese ? "支出" : "Expense",
                    value: "-\(formatExact(entry.monthExpense))",
                    color: .red
                )
                Divider().frame(height: 22)
                let balance = entry.monthIncome - entry.monthExpense
                summaryItem(
                    title: entry.isChinese ? "結餘" : "Balance",
                    value: formatExact(balance),
                    color: balance >= 0 ? .primary : .red
                )
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
    
    // MARK: - Helpers
    private func summaryItem(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }
    
    private func daysInCurrentMonth() -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: entry.date),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: entry.date)) else {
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
    
    private func daysInCurrentWeek() -> [Date?] {
        guard let weekInterval = calendar.dateInterval(of: .weekOfMonth, for: entry.date) else { return [] }
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: weekInterval.start)
        }
    }
    
    private func monthYearString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = entry.isChinese ? "yyyy年 M月" : "MMMM yyyy"
        return df.string(from: date)
    }
    
    private func formatExact(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

// MARK: - Widget Definition
struct BudgetCalendarWidget: Widget {
    let kind: String = "BudgetCalendarWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CalendarWidgetProvider()) { entry in
            BudgetCalendarWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Budget Calendar")
        .description("View your monthly calendar, income, expense, and balance at a glance.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
