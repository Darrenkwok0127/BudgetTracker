import SwiftUI

// MARK: - Exact Decimal Calculator Engine
enum CalculatorMath {
    private static let maxFractionDigits = 6
    private static let maxDisplayFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter
    }()
    
    static func isOperator(_ ch: Character) -> Bool {
        ch == "+" || ch == "-" || ch == "−" || ch == "×" || ch == "*" || ch == "÷" || ch == "/"
    }
    
    static func normalize(_ expr: String) -> String {
        expr
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
    }
    
    static func hasOperator(_ expr: String) -> Bool {
        let normalized = normalize(expr)
        guard !normalized.isEmpty else { return false }
        let start = normalized.hasPrefix("-") ? normalized.index(after: normalized.startIndex) : normalized.startIndex
        return normalized[start...].contains(where: { isOperator($0) })
    }
    
    static func sanitizedInitialExpression(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
        guard !trimmed.isEmpty else { return "0" }
        if let _ = evaluate(trimmed) {
            return trimmed
                .replacingOccurrences(of: "-", with: "−")
                .replacingOccurrences(of: "*", with: "×")
                .replacingOccurrences(of: "/", with: "÷")
        }
        return "0"
    }
    
    static func appendDigit(_ digit: String, to expr: String) -> String {
        let current = expr.isEmpty ? "0" : expr
        let lastSegment = current.components(separatedBy: CharacterSet(charactersIn: "+-−×*÷/")).last ?? ""
        
        if digit == "." {
            if lastSegment.contains(".") { return current }
            if lastSegment.isEmpty {
                return current + "0."
            }
            return current + "."
        }
        
        // Replace standalone leading "0" in the current segment (except when typing decimals like "0.5")
        if lastSegment == "0" {
            let prefix = current.dropLast(1)
            return String(prefix) + digit
        }
        return current + digit
    }
    
    static func appendOperator(_ op: String, to expr: String) -> String {
        let displayOp: String
        switch op {
        case "-": displayOp = "−"
        case "*": displayOp = "×"
        case "/": displayOp = "÷"
        default: displayOp = op
        }
        
        var updated = expr.isEmpty ? "0" : expr
        if let last = updated.last, isOperator(last) || last == "." {
            // Avoid stripping a lone leading minus sign when changing nothing else
            if updated.count == 1 && (updated == "-" || updated == "−") {
                return displayOp == "−" ? updated : "0" + displayOp
            }
            updated.removeLast()
        }
        return updated + displayOp
    }
    
    static func backspace(_ expr: String) -> String {
        if expr.count <= 1 {
            return "0"
        }
        return String(expr.dropLast())
    }
    
    enum EvalResult: Equatable {
        case value(Decimal)
        case divisionByZero
        case invalid
    }
    
    /// Evaluates +, -, *, / with standard operator precedence using exact base-10 Decimal arithmetic.
    static func evaluateDetailed(_ rawExpr: String) -> EvalResult {
        var expr = normalize(rawExpr)
        // Strip trailing operators or dots so live preview works mid-entry (e.g. "12+" -> 12)
        while let last = expr.last, isOperator(last) || last == "." {
            expr.removeLast()
        }
        guard !expr.isEmpty else { return .invalid }
        
        // Tokenize into numbers and binary operators (supporting a leading unary minus)
        var numbers: [Decimal] = []
        var operators: [Character] = []
        var currentNum = ""
        
        for (idx, ch) in expr.enumerated() {
            if isOperator(ch) {
                if ch == "-" && currentNum.isEmpty && (idx == 0 || numbers.count == operators.count) {
                    currentNum.append(ch)
                } else {
                    guard let dec = Decimal(string: currentNum) else { return .invalid }
                    numbers.append(dec)
                    operators.append(ch)
                    currentNum = ""
                }
            } else if ch.isNumber || ch == "." {
                currentNum.append(ch)
            } else {
                return .invalid
            }
        }
        
        guard let lastDec = Decimal(string: currentNum) else { return .invalid }
        numbers.append(lastDec)
        
        guard numbers.count == operators.count + 1 else { return .invalid }
        
        // Pass 1: Multiplication & Division (left to right)
        var reducedNumbers: [Decimal] = [numbers[0]]
        var reducedOps: [Character] = []
        
        for i in operators.indices {
            let op = operators[i]
            let rhs = numbers[i + 1]
            if op == "*" {
                reducedNumbers[reducedNumbers.count - 1] *= rhs
            } else if op == "/" {
                if rhs == 0 {
                    return .divisionByZero
                }
                let lhs = reducedNumbers[reducedNumbers.count - 1]
                var quotient = lhs / rhs
                var rounded = Decimal()
                NSDecimalRound(&rounded, &quotient, maxFractionDigits, .plain)
                reducedNumbers[reducedNumbers.count - 1] = rounded
            } else {
                reducedOps.append(op)
                reducedNumbers.append(rhs)
            }
        }
        
        // Pass 2: Addition & Subtraction (left to right)
        var total = reducedNumbers[0]
        for i in reducedOps.indices {
            if reducedOps[i] == "+" {
                total += reducedNumbers[i + 1]
            } else {
                total -= reducedNumbers[i + 1]
            }
        }
        
        var finalRounded = Decimal()
        NSDecimalRound(&finalRounded, &total, maxFractionDigits, .plain)
        if finalRounded == 0 {
            finalRounded = 0
        }
        return .value(finalRounded)
    }
    
    static func evaluate(_ rawExpr: String) -> Decimal? {
        if case .value(let val) = evaluateDetailed(rawExpr) {
            return val
        }
        return nil
    }
    
    static func evaluateDouble(_ rawExpr: String) -> Double? {
        guard let dec = evaluate(rawExpr) else { return nil }
        return NSDecimalNumber(decimal: dec).doubleValue
    }
    
    static func format(_ value: Decimal) -> String {
        let clean = (value == 0) ? Decimal(0) : value
        return maxDisplayFormatter.string(from: NSDecimalNumber(decimal: clean)) ?? NSDecimalNumber(decimal: clean).stringValue
    }
}

// MARK: - Compact Calculator Button for Amount Form Rows
struct CalculatorPadButton: View {
    @EnvironmentObject var store: BudgetStore
    @Binding var text: String
    var currencyLabel: String = ""
    var allowZeroOrNegative: Bool = false
    var allowEmptyClear: Bool = false
    @State private var showCalculator = false
    
    init(
        text: Binding<String>,
        currencyLabel: String = "",
        allowZeroOrNegative: Bool = false,
        allowEmptyClear: Bool = false
    ) {
        self._text = text
        self.currencyLabel = currencyLabel
        self.allowZeroOrNegative = allowZeroOrNegative
        self.allowEmptyClear = allowEmptyClear
    }
    
    var body: some View {
        Button {
            showCalculator = true
        } label: {
            Image(systemName: "plus.forwardslash.minus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 30, height: 30)
                .background(Color.accentColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(store.t("Calculator", "計算機"))
        .sheet(isPresented: $showCalculator) {
            CalculatorPadSheet(
                amountText: $text,
                currencyLabel: currencyLabel,
                allowZeroOrNegative: allowZeroOrNegative,
                allowEmptyClear: allowEmptyClear
            )
        }
    }
}

// MARK: - Read-Only Money Amount Text Row (Opens CalculatorPadSheet on Tap)
struct CalculatorAmountField: View {
    @EnvironmentObject var store: BudgetStore
    @Binding var text: String
    var placeholder: String = "0.00"
    var currencyLabel: String = ""
    var leadingLabel: String? = nil
    var showLeadingCurrency: Bool = false
    var font: Font = .body
    var allowZeroOrNegative: Bool = false
    var allowEmptyClear: Bool = false
    @State private var showCalculator = false
    
    private var displayValue: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? placeholder : trimmed
    }
    
    private var isPlaceholder: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        Button {
            showCalculator = true
        } label: {
            HStack(spacing: 8) {
                if let leadingLabel = leadingLabel {
                    Text(leadingLabel)
                        .foregroundStyle(Color.primary)
                    Spacer()
                } else if showLeadingCurrency && !currencyLabel.isEmpty {
                    Text(currencyLabel)
                        .bold()
                        .foregroundStyle(Color.primary)
                }
                
                Text(displayValue)
                    .font(font)
                    .foregroundStyle(isPlaceholder ? Color.secondary : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                
                if leadingLabel == nil {
                    Spacer()
                }
                
                Image(systemName: "plus.forwardslash.minus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 30, height: 30)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(leadingLabel ?? store.t("Amount", "金額"))
        .accessibilityValue(isPlaceholder ? placeholder : displayValue)
        .sheet(isPresented: $showCalculator) {
            CalculatorPadSheet(
                amountText: $text,
                currencyLabel: currencyLabel,
                allowZeroOrNegative: allowZeroOrNegative,
                allowEmptyClear: allowEmptyClear
            )
        }
    }
}

// MARK: - Reusable Calculator Pad Sheet
struct CalculatorPadSheet: View {
    @EnvironmentObject var store: BudgetStore
    @Environment(\.dismiss) private var dismiss
    
    @Binding var amountText: String
    let currencyLabel: String
    let allowZeroOrNegative: Bool
    let allowEmptyClear: Bool
    
    @State private var expression: String
    
    private let accentBlue = Color(red: 0, green: 0.47, blue: 0.83)
    private let accentTeal = Color(red: 0.25, green: 0.7, blue: 0.65)
    
    init(
        amountText: Binding<String>,
        currencyLabel: String = "",
        allowZeroOrNegative: Bool = false,
        allowEmptyClear: Bool = false
    ) {
        self._amountText = amountText
        self.currencyLabel = currencyLabel
        self.allowZeroOrNegative = allowZeroOrNegative
        self.allowEmptyClear = allowEmptyClear
        self._expression = State(initialValue: CalculatorMath.sanitizedInitialExpression(from: amountText.wrappedValue))
    }
    
    private var evalResult: CalculatorMath.EvalResult {
        CalculatorMath.evaluateDetailed(expression)
    }
    
    private var canApply: Bool {
        switch evalResult {
        case .value(let val):
            if allowZeroOrNegative { return true }
            return val > 0
        case .divisionByZero, .invalid:
            return false
        }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                // Display
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if !currencyLabel.isEmpty {
                            Text(currencyLabel)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text(expression)
                            .font(.system(size: 38, weight: .regular, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                            .foregroundStyle(Color.primary)
                    }
                    
                    Group {
                        switch evalResult {
                        case .value(let val):
                            if CalculatorMath.hasOperator(expression) {
                                Text("= \(CalculatorMath.format(val))")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(accentTeal)
                            } else if !allowZeroOrNegative && val <= 0 {
                                Text(store.t("Enter an amount greater than 0", "請輸入大於 0 的金額"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(" ")
                                    .font(.caption)
                            }
                        case .divisionByZero:
                            Text(store.t("Cannot divide by 0", "不能除以 0"))
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                        case .invalid:
                            Text(store.t("Invalid expression", "算式無效"))
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                        }
                    }
                    .frame(height: 20)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .background(Color.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                
                // Keypad
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        calcActionKey("C", tint: .orange) { expression = "0" }
                        calcImageKey("delete.left", tint: accentTeal) {
                            expression = CalculatorMath.backspace(expression)
                        }
                        calcActionKey("÷", tint: accentTeal) {
                            expression = CalculatorMath.appendOperator("÷", to: expression)
                        }
                        calcActionKey("×", tint: accentTeal) {
                            expression = CalculatorMath.appendOperator("×", to: expression)
                        }
                    }
                    
                    HStack(spacing: 8) {
                        calcDigitKey("7")
                        calcDigitKey("8")
                        calcDigitKey("9")
                        calcActionKey("−", tint: accentTeal) {
                            expression = CalculatorMath.appendOperator("−", to: expression)
                        }
                    }
                    
                    HStack(spacing: 8) {
                        calcDigitKey("4")
                        calcDigitKey("5")
                        calcDigitKey("6")
                        calcActionKey("+", tint: accentTeal) {
                            expression = CalculatorMath.appendOperator("+", to: expression)
                        }
                    }
                    
                    HStack(spacing: 8) {
                        calcDigitKey("1")
                        calcDigitKey("2")
                        calcDigitKey("3")
                        calcActionKey("=", tint: .white, background: accentTeal) {
                            commitEquals()
                        }
                    }
                    
                    HStack(spacing: 8) {
                        Button {
                            expression = CalculatorMath.appendDigit("0", to: expression)
                        } label: {
                            Text("0")
                                .font(.title2.bold())
                                .foregroundStyle(Color.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(Color.keyBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        
                        HStack(spacing: 8) {
                            calcDigitKey(".")
                            Button {
                                applyAndDismiss()
                            } label: {
                                Image(systemName: "checkmark")
                                    .font(.title2.bold())
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 54)
                                    .background(canApply ? accentBlue : Color.gray.opacity(0.4))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canApply)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                
                Spacer(minLength: 0)
            }
            .padding(14)
            .navigationTitle(store.t("Calculator", "計算機"))
            .iOSInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel", "取消")) { dismiss() }
                }
                if allowEmptyClear {
                    ToolbarItem(placement: .primaryAction) {
                        Button(store.t("Clear", "清空")) {
                            amountText = ""
                            dismiss()
                        }
                    }
                }
            }
        }
        .presentationDetents([.height(470), .medium])
        .presentationDragIndicator(.visible)
    }
    
    private func calcDigitKey(_ digit: String) -> some View {
        Button {
            expression = CalculatorMath.appendDigit(digit, to: expression)
        } label: {
            Text(digit)
                .font(.title2.bold())
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Color.keyBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    private func calcActionKey(_ text: String, tint: Color, background: Color = Color.keyBackground, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.title2.bold())
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    private func calcImageKey(_ systemName: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3.bold())
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Color.keyBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    private func commitEquals() {
        if case .value(let val) = evalResult {
            expression = CalculatorMath.format(val)
        }
    }
    
    private func applyAndDismiss() {
        if case .value(let val) = evalResult {
            if !allowZeroOrNegative && val <= 0 { return }
            amountText = CalculatorMath.format(val)
            dismiss()
        }
    }
}
