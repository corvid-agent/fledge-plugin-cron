import Foundation

// MARK: - Error Types

public enum CronError: Error, CustomStringConvertible, Equatable {
    case invalidFieldCount(Int)
    case invalidField(String, field: String, reason: String)
    case invalidValue(String, field: String, min: Int, max: Int)

    public var description: String {
        switch self {
        case .invalidFieldCount(let count):
            return "Expected 5 fields, got \(count)"
        case .invalidField(let value, let field, let reason):
            return "Invalid \(field) field '\(value)': \(reason)"
        case .invalidValue(let value, let field, let min, let max):
            return "Invalid \(field) field '\(value)': value must be between \(min) and \(max)"
        }
    }
}

// MARK: - Data Types

public struct CronField: Equatable {
    public let values: Set<Int>
    public let original: String
    public let isWildcard: Bool
    public let step: Int?
    public let rangeStart: Int?
    public let rangeEnd: Int?

    public init(values: Set<Int>, original: String, isWildcard: Bool,
                step: Int? = nil, rangeStart: Int? = nil, rangeEnd: Int? = nil) {
        self.values = values
        self.original = original
        self.isWildcard = isWildcard
        self.step = step
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
    }
}

public struct CronExpression: Equatable {
    public let minute: CronField
    public let hour: CronField
    public let dayOfMonth: CronField
    public let month: CronField
    public let dayOfWeek: CronField
    public let raw: String

    public init(minute: CronField, hour: CronField, dayOfMonth: CronField,
                month: CronField, dayOfWeek: CronField, raw: String) {
        self.minute = minute
        self.hour = hour
        self.dayOfMonth = dayOfMonth
        self.month = month
        self.dayOfWeek = dayOfWeek
        self.raw = raw
    }
}

// MARK: - Named Value Lookups

public let dayOfWeekNames: [String: Int] = [
    "SUN": 0, "MON": 1, "TUE": 2, "WED": 3, "THU": 4, "FRI": 5, "SAT": 6,
]

public let monthNames: [String: Int] = [
    "JAN": 1, "FEB": 2, "MAR": 3, "APR": 4, "MAY": 5, "JUN": 6,
    "JUL": 7, "AUG": 8, "SEP": 9, "OCT": 10, "NOV": 11, "DEC": 12,
]

// MARK: - Parsing

public func resolveNamedValue(_ s: String, fieldName: String) -> Int? {
    let upper = s.uppercased()
    if fieldName == "day-of-week" {
        return dayOfWeekNames[upper]
    } else if fieldName == "month" {
        return monthNames[upper]
    }
    return nil
}

public func parseValue(_ s: String, fieldName: String, min: Int, max: Int) throws -> Int {
    if let named = resolveNamedValue(s, fieldName: fieldName) {
        if named < min || named > max {
            throw CronError.invalidValue(s, field: fieldName, min: min, max: max)
        }
        return named
    }
    guard let val = Int(s) else {
        throw CronError.invalidField(s, field: fieldName, reason: "not a valid number or name")
    }
    if val < min || val > max {
        throw CronError.invalidValue(String(val), field: fieldName, min: min, max: max)
    }
    return val
}

public func parseCronField(_ field: String, fieldName: String, min: Int, max: Int) throws -> CronField {
    var values = Set<Int>()
    let isWildcard = field == "*" || field.hasPrefix("*/")
    var step: Int? = nil
    var rangeStart: Int? = nil
    var rangeEnd: Int? = nil

    let parts = field.split(separator: ",").map(String.init)

    for part in parts {
        if part.contains("/") {
            let slashParts = part.split(separator: "/").map(String.init)
            guard slashParts.count == 2, let stepVal = Int(slashParts[1]), stepVal > 0 else {
                throw CronError.invalidField(field, field: fieldName, reason: "invalid step value")
            }
            step = stepVal
            let base = slashParts[0]
            var start = min
            var end = max
            if base != "*" {
                if base.contains("-") {
                    let rangeParts = base.split(separator: "-").map(String.init)
                    guard rangeParts.count == 2 else {
                        throw CronError.invalidField(field, field: fieldName, reason: "invalid range")
                    }
                    start = try parseValue(rangeParts[0], fieldName: fieldName, min: min, max: max)
                    end = try parseValue(rangeParts[1], fieldName: fieldName, min: min, max: max)
                } else {
                    start = try parseValue(base, fieldName: fieldName, min: min, max: max)
                    end = max
                }
            }
            rangeStart = start
            rangeEnd = end
            var i = start
            while i <= end {
                values.insert(i)
                i += stepVal
            }
        } else if part.contains("-") {
            let rangeParts = part.split(separator: "-").map(String.init)
            guard rangeParts.count == 2 else {
                throw CronError.invalidField(field, field: fieldName, reason: "invalid range")
            }
            let start = try parseValue(rangeParts[0], fieldName: fieldName, min: min, max: max)
            let end = try parseValue(rangeParts[1], fieldName: fieldName, min: min, max: max)
            if start > end {
                // Wrap-around support (e.g., FRI-MON for day-of-week)
                for i in start...max { values.insert(i) }
                for i in min...end { values.insert(i) }
            } else {
                for i in start...end { values.insert(i) }
            }
            rangeStart = start
            rangeEnd = end
        } else if part == "*" {
            for i in min...max { values.insert(i) }
        } else {
            let val = try parseValue(part, fieldName: fieldName, min: min, max: max)
            values.insert(val)
        }
    }

    return CronField(values: values, original: field, isWildcard: isWildcard,
                     step: step, rangeStart: rangeStart, rangeEnd: rangeEnd)
}

// MARK: - Preset Expansion

public func expandPreset(_ expr: String) -> String? {
    switch expr.lowercased() {
    case "@hourly":   return "0 * * * *"
    case "@daily", "@midnight": return "0 0 * * *"
    case "@weekly":   return "0 0 * * 0"
    case "@monthly":  return "0 0 1 * *"
    case "@yearly", "@annually": return "0 0 1 1 *"
    default: return nil
    }
}

public func parseCron(_ input: String) throws -> CronExpression {
    let expr = expandPreset(input) ?? input
    let fields = expr.split(separator: " ").map(String.init)
    guard fields.count == 5 else {
        throw CronError.invalidFieldCount(fields.count)
    }

    let minute     = try parseCronField(fields[0], fieldName: "minute",       min: 0,  max: 59)
    let hour       = try parseCronField(fields[1], fieldName: "hour",         min: 0,  max: 23)
    let dayOfMonth = try parseCronField(fields[2], fieldName: "day-of-month", min: 1,  max: 31)
    let month      = try parseCronField(fields[3], fieldName: "month",        min: 1,  max: 12)
    let dayOfWeek  = try parseCronField(fields[4], fieldName: "day-of-week",  min: 0,  max: 6)

    return CronExpression(minute: minute, hour: hour, dayOfMonth: dayOfMonth,
                          month: month, dayOfWeek: dayOfWeek, raw: expr)
}

// MARK: - Validation

/// Returns nil if valid, or an error description if invalid.
public func validateCron(_ input: String) -> String? {
    do {
        _ = try parseCron(input)
        return nil
    } catch {
        return "\(error)"
    }
}

// MARK: - Explain

public func dayOfWeekLabel(_ n: Int) -> String {
    switch n {
    case 0: return "Sunday"
    case 1: return "Monday"
    case 2: return "Tuesday"
    case 3: return "Wednesday"
    case 4: return "Thursday"
    case 5: return "Friday"
    case 6: return "Saturday"
    default: return "day \(n)"
    }
}

public func monthLabel(_ n: Int) -> String {
    switch n {
    case 1:  return "January"
    case 2:  return "February"
    case 3:  return "March"
    case 4:  return "April"
    case 5:  return "May"
    case 6:  return "June"
    case 7:  return "July"
    case 8:  return "August"
    case 9:  return "September"
    case 10: return "October"
    case 11: return "November"
    case 12: return "December"
    default: return "month \(n)"
    }
}

public func ordinal(_ n: Int) -> String {
    let tens = n % 100
    let suffix: String
    if tens >= 11 && tens <= 13 {
        suffix = "th"
    } else {
        switch n % 10 {
        case 1: suffix = "st"
        case 2: suffix = "nd"
        case 3: suffix = "rd"
        default: suffix = "th"
        }
    }
    return "\(n)\(suffix)"
}

public func explainCron(_ cron: CronExpression) -> String {
    var parts: [String] = []

    // Time description
    let timeDesc: String
    if cron.minute.isWildcard && cron.minute.step != nil {
        timeDesc = "Every \(cron.minute.step!) minutes"
    } else if cron.hour.isWildcard && cron.hour.step != nil && cron.minute.values.count == 1 {
        let m = cron.minute.values.sorted().first!
        timeDesc = "At minute \(m), every \(cron.hour.step!) hours"
    } else if cron.minute.isWildcard && cron.hour.isWildcard {
        timeDesc = "Every minute"
    } else if cron.minute.values.count == 1 && cron.hour.isWildcard && cron.hour.step == nil {
        let m = cron.minute.values.sorted().first!
        timeDesc = "At minute \(m) of every hour"
    } else if cron.minute.values.count == 1 && cron.hour.values.count == 1 {
        let m = cron.minute.values.sorted().first!
        let h = cron.hour.values.sorted().first!
        timeDesc = "At \(String(format: "%02d:%02d", h, m))"
    } else if cron.minute.values.count == 1
                && cron.hour.rangeStart != nil && cron.hour.rangeEnd != nil
                && cron.hour.step == nil {
        let m = cron.minute.values.sorted().first!
        let hStart = cron.hour.rangeStart!
        let hEnd = cron.hour.rangeEnd!
        if m == 0 {
            timeDesc = "Every hour from \(String(format: "%02d:00", hStart)) to \(String(format: "%02d:00", hEnd))"
        } else {
            timeDesc = "At minute \(m), every hour from \(String(format: "%02d", hStart)) to \(String(format: "%02d", hEnd))"
        }
    } else if cron.minute.values.count == 1 && cron.hour.values.count > 1 {
        let m = cron.minute.values.sorted().first!
        let hours = cron.hour.values.sorted().map { String(format: "%02d:%02d", $0, m) }
        timeDesc = "At \(hours.joined(separator: ", "))"
    } else {
        let mins = cron.minute.values.sorted().map(String.init).joined(separator: ", ")
        let hrs = cron.hour.values.sorted().map(String.init).joined(separator: ", ")
        timeDesc = "At minute \(mins) past hour \(hrs)"
    }
    parts.append(timeDesc)

    // Day of month
    if !cron.dayOfMonth.isWildcard && cron.dayOfMonth.values.count < 31 {
        let days = cron.dayOfMonth.values.sorted()
        if days.count == 1 {
            parts.append("on day \(days[0]) of the month")
        } else {
            let dayStrs = days.map { ordinal($0) }
            parts.append("on the \(dayStrs.joined(separator: ", ")) of the month")
        }
    }

    // Month
    if !cron.month.isWildcard && cron.month.values.count < 12 {
        let months = cron.month.values.sorted().map { monthLabel($0) }
        if months.count == 1 {
            parts.append("in \(months[0])")
        } else {
            parts.append("in \(months.joined(separator: ", "))")
        }
    }

    // Day of week
    if !cron.dayOfWeek.isWildcard && cron.dayOfWeek.values.count < 7 {
        let days = cron.dayOfWeek.values.sorted()
        if days.count == 1 {
            parts.append("every \(dayOfWeekLabel(days[0]))")
        } else if cron.dayOfWeek.rangeStart != nil && cron.dayOfWeek.rangeEnd != nil {
            let start = cron.dayOfWeek.rangeStart!
            let end = cron.dayOfWeek.rangeEnd!
            parts.append("\(dayOfWeekLabel(start)) through \(dayOfWeekLabel(end))")
        } else {
            let dayNames = days.map { dayOfWeekLabel($0) }
            parts.append("on \(dayNames.joined(separator: ", "))")
        }
    }

    var result = parts[0]
    if parts.count > 1 {
        result += ", " + parts[1...].joined(separator: ", ")
    }
    return result
}

// MARK: - Next Occurrences

public func matchesCron(_ date: Date, _ cron: CronExpression, calendar: Calendar) -> Bool {
    let components = calendar.dateComponents([.minute, .hour, .day, .month, .weekday], from: date)
    guard let minute = components.minute,
          let hour = components.hour,
          let day = components.day,
          let month = components.month,
          let weekday = components.weekday else {
        return false
    }

    // Calendar weekday: 1=Sunday ... 7=Saturday
    // Cron weekday:     0=Sunday ... 6=Saturday
    let cronWeekday = weekday - 1

    return cron.minute.values.contains(minute)
        && cron.hour.values.contains(hour)
        && cron.dayOfMonth.values.contains(day)
        && cron.month.values.contains(month)
        && cron.dayOfWeek.values.contains(cronWeekday)
}

public func nextOccurrences(_ cron: CronExpression, count: Int, from: Date = Date()) -> [Date] {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    var results: [Date] = []

    // Start from the next minute boundary
    var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: from)
    components.second = 0
    guard var current = calendar.date(from: components) else { return results }
    current = calendar.date(byAdding: .minute, value: 1, to: current)!

    let maxIterations = 525_960 // ~1 year of minutes

    var iterations = 0
    while results.count < count && iterations < maxIterations {
        if matchesCron(current, cron, calendar: calendar) {
            results.append(current)
            current = calendar.date(byAdding: .minute, value: 1, to: current)!
            iterations += 1
            continue
        }

        let comp = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: current)

        // Skip non-matching months
        if !cron.month.values.contains(comp.month!) {
            var nextComp = DateComponents()
            nextComp.year = comp.year
            nextComp.day = 1
            nextComp.hour = 0
            nextComp.minute = 0
            var nextMonth = comp.month!
            var nextYear = comp.year!
            repeat {
                nextMonth += 1
                if nextMonth > 12 {
                    nextMonth = 1
                    nextYear += 1
                }
            } while !cron.month.values.contains(nextMonth)
            nextComp.month = nextMonth
            nextComp.year = nextYear
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        // Skip non-matching days
        if !cron.dayOfMonth.isWildcard && !cron.dayOfMonth.values.contains(comp.day!) {
            var nextComp = calendar.dateComponents([.year, .month, .day], from: current)
            nextComp.hour = 0
            nextComp.minute = 0
            nextComp.day! += 1
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        // Skip non-matching hours
        if !cron.hour.values.contains(comp.hour!) {
            var nextComp = calendar.dateComponents([.year, .month, .day, .hour], from: current)
            nextComp.minute = 0
            nextComp.hour! += 1
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        current = calendar.date(byAdding: .minute, value: 1, to: current)!
        iterations += 1
    }

    return results
}

/// Compute next occurrences from a fixed reference date (useful for testing).
public func nextOccurrences(_ cron: CronExpression, count: Int, from: Date, calendar: Calendar) -> [Date] {
    var results: [Date] = []

    var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: from)
    components.second = 0
    guard var current = calendar.date(from: components) else { return results }
    current = calendar.date(byAdding: .minute, value: 1, to: current)!

    let maxIterations = 525_960

    var iterations = 0
    while results.count < count && iterations < maxIterations {
        if matchesCron(current, cron, calendar: calendar) {
            results.append(current)
            current = calendar.date(byAdding: .minute, value: 1, to: current)!
            iterations += 1
            continue
        }

        let comp = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: current)

        if !cron.month.values.contains(comp.month!) {
            var nextComp = DateComponents()
            nextComp.year = comp.year
            nextComp.day = 1
            nextComp.hour = 0
            nextComp.minute = 0
            var nextMonth = comp.month!
            var nextYear = comp.year!
            repeat {
                nextMonth += 1
                if nextMonth > 12 {
                    nextMonth = 1
                    nextYear += 1
                }
            } while !cron.month.values.contains(nextMonth)
            nextComp.month = nextMonth
            nextComp.year = nextYear
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        if !cron.dayOfMonth.isWildcard && !cron.dayOfMonth.values.contains(comp.day!) {
            var nextComp = calendar.dateComponents([.year, .month, .day], from: current)
            nextComp.hour = 0
            nextComp.minute = 0
            nextComp.day! += 1
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        if !cron.hour.values.contains(comp.hour!) {
            var nextComp = calendar.dateComponents([.year, .month, .day, .hour], from: current)
            nextComp.minute = 0
            nextComp.hour! += 1
            if let jumped = calendar.date(from: nextComp) {
                current = jumped
                iterations += 1
                continue
            }
        }

        current = calendar.date(byAdding: .minute, value: 1, to: current)!
        iterations += 1
    }

    return results
}

// MARK: - Formatting

public func formatDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "EEE, dd MMM yyyy 'at' HH:mm"
    formatter.locale = Locale(identifier: "en_US_POSIX")
    return formatter.string(from: date)
}

public func formatDate(_ date: Date, timeZone: TimeZone) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "EEE, dd MMM yyyy 'at' HH:mm"
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    return formatter.string(from: date)
}

// MARK: - Presets

public struct CronPreset {
    public let alias: String
    public let expression: String
    public let description: String

    public init(alias: String, expression: String, description: String) {
        self.alias = alias
        self.expression = expression
        self.description = description
    }
}

public let presets: [CronPreset] = [
    CronPreset(alias: "@hourly",   expression: "0 * * * *",     description: "At the start of every hour"),
    CronPreset(alias: "@daily",    expression: "0 0 * * *",     description: "At midnight every day"),
    CronPreset(alias: "@weekly",   expression: "0 0 * * 0",     description: "At midnight every Sunday"),
    CronPreset(alias: "@monthly",  expression: "0 0 1 * *",     description: "At midnight on the 1st of every month"),
    CronPreset(alias: "@yearly",   expression: "0 0 1 1 *",     description: "At midnight on January 1st"),
    CronPreset(alias: "@annually", expression: "0 0 1 1 *",     description: "At midnight on January 1st"),
    CronPreset(alias: "*/5 * * * *",  expression: "*/5 * * * *",  description: "Every 5 minutes"),
    CronPreset(alias: "*/15 * * * *", expression: "*/15 * * * *", description: "Every 15 minutes"),
    CronPreset(alias: "*/30 * * * *", expression: "*/30 * * * *", description: "Every 30 minutes"),
    CronPreset(alias: "0 */2 * * *",  expression: "0 */2 * * *",  description: "Every 2 hours"),
    CronPreset(alias: "0 9-17 * * MON-FRI", expression: "0 9-17 * * 1-5", description: "Every hour during business hours"),
]

// MARK: - Test Helpers

/// Decomposed date components for testing without requiring Foundation in test files.
public struct DateParts: Equatable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let hour: Int
    public let minute: Int
    public let weekday: Int // 1=Sunday ... 7=Saturday (Calendar convention)

    public init(year: Int, month: Int, day: Int, hour: Int, minute: Int, weekday: Int) {
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.weekday = weekday
    }
}

/// Create a UTC date from components. Returns nil on invalid input.
public func makeUTCDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date? {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: 0))
}

/// Extract date parts from a Date in UTC.
public func utcParts(_ date: Date) -> DateParts {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    let comp = cal.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: date)
    return DateParts(year: comp.year!, month: comp.month!, day: comp.day!,
                     hour: comp.hour!, minute: comp.minute!, weekday: comp.weekday!)
}

/// Compute next occurrences in UTC from the given date components.
public func nextOccurrencesUTC(_ cron: CronExpression, count: Int,
                                fromYear: Int, fromMonth: Int, fromDay: Int,
                                fromHour: Int, fromMinute: Int) -> [Date] {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    guard let from = makeUTCDate(year: fromYear, month: fromMonth, day: fromDay,
                                  hour: fromHour, minute: fromMinute) else {
        return []
    }
    return nextOccurrences(cron, count: count, from: from, calendar: cal)
}

/// Format a date in UTC for display.
public func formatDateUTC(_ date: Date) -> String {
    return formatDate(date, timeZone: TimeZone(identifier: "UTC")!)
}
