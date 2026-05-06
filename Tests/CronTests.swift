import XCTest
@testable import CronLib

// MARK: - Field Parsing Tests

final class ParseFieldTests: XCTestCase {

    // Wildcard
    func testWildcardMinute() throws {
        let field = try parseCronField("*", fieldName: "minute", min: 0, max: 59)
        XCTAssertTrue(field.isWildcard)
        XCTAssertEqual(field.values.count, 60)
        XCTAssertTrue(field.values.contains(0))
        XCTAssertTrue(field.values.contains(59))
    }

    func testWildcardHour() throws {
        let field = try parseCronField("*", fieldName: "hour", min: 0, max: 23)
        XCTAssertEqual(field.values.count, 24)
    }

    func testWildcardDayOfMonth() throws {
        let field = try parseCronField("*", fieldName: "day-of-month", min: 1, max: 31)
        XCTAssertEqual(field.values.count, 31)
        XCTAssertTrue(field.values.contains(1))
        XCTAssertTrue(field.values.contains(31))
        XCTAssertFalse(field.values.contains(0))
    }

    // Ranges
    func testRange() throws {
        let field = try parseCronField("1-5", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([1, 2, 3, 4, 5]))
        XCTAssertFalse(field.isWildcard)
    }

    func testRangeHour() throws {
        let field = try parseCronField("9-17", fieldName: "hour", min: 0, max: 23)
        XCTAssertEqual(field.values, Set(9...17))
    }

    func testWrapAroundRange() throws {
        let field = try parseCronField("5-2", fieldName: "day-of-week", min: 0, max: 6)
        // FRI-TUE: 5, 6, 0, 1, 2
        XCTAssertEqual(field.values, Set([0, 1, 2, 5, 6]))
    }

    // Steps
    func testStepWildcard() throws {
        let field = try parseCronField("*/5", fieldName: "minute", min: 0, max: 59)
        XCTAssertTrue(field.isWildcard)
        XCTAssertEqual(field.step, 5)
        XCTAssertEqual(field.values, Set([0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55]))
    }

    func testStepEvery15Minutes() throws {
        let field = try parseCronField("*/15", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([0, 15, 30, 45]))
    }

    func testStepWithRange() throws {
        let field = try parseCronField("1-10/2", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([1, 3, 5, 7, 9]))
    }

    func testStepFromValue() throws {
        let field = try parseCronField("5/10", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([5, 15, 25, 35, 45, 55]))
    }

    // Lists
    func testList() throws {
        let field = try parseCronField("1,3,5", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([1, 3, 5]))
    }

    func testListHours() throws {
        let field = try parseCronField("0,6,12,18", fieldName: "hour", min: 0, max: 23)
        XCTAssertEqual(field.values, Set([0, 6, 12, 18]))
    }

    func testListDaysOfWeek() throws {
        let field = try parseCronField("1,3,5", fieldName: "day-of-week", min: 0, max: 6)
        XCTAssertEqual(field.values, Set([1, 3, 5]))
    }

    // Named values
    func testNamedMonths() throws {
        let field = try parseCronField("JAN", fieldName: "month", min: 1, max: 12)
        XCTAssertEqual(field.values, Set([1]))
    }

    func testNamedMonthRange() throws {
        let field = try parseCronField("MAR-JUN", fieldName: "month", min: 1, max: 12)
        XCTAssertEqual(field.values, Set([3, 4, 5, 6]))
    }

    func testNamedDayOfWeek() throws {
        let field = try parseCronField("MON", fieldName: "day-of-week", min: 0, max: 6)
        XCTAssertEqual(field.values, Set([1]))
    }

    func testNamedDayRange() throws {
        let field = try parseCronField("MON-FRI", fieldName: "day-of-week", min: 0, max: 6)
        XCTAssertEqual(field.values, Set([1, 2, 3, 4, 5]))
    }

    func testNamedDayCaseInsensitive() throws {
        let field = try parseCronField("mon", fieldName: "day-of-week", min: 0, max: 6)
        XCTAssertEqual(field.values, Set([1]))
    }

    // Single values
    func testSingleValue() throws {
        let field = try parseCronField("30", fieldName: "minute", min: 0, max: 59)
        XCTAssertEqual(field.values, Set([30]))
        XCTAssertFalse(field.isWildcard)
    }
}

// MARK: - Validation / Error Tests

final class ValidationTests: XCTestCase {

    func testValidExpression() {
        XCTAssertNil(validateCron("0 0 * * *"))
    }

    func testValidWithNames() {
        XCTAssertNil(validateCron("0 9 * * MON-FRI"))
    }

    func testTooFewFields() {
        XCTAssertNotNil(validateCron("0 0 *"))
    }

    func testTooManyFields() {
        XCTAssertNotNil(validateCron("0 0 * * * *"))
    }

    func testMinuteOutOfRange() {
        XCTAssertNotNil(validateCron("60 * * * *"))
    }

    func testHourOutOfRange() {
        XCTAssertNotNil(validateCron("0 25 * * *"))
    }

    func testDayOfMonthOutOfRange() {
        XCTAssertNotNil(validateCron("0 0 32 * *"))
    }

    func testMonthOutOfRange() {
        XCTAssertNotNil(validateCron("0 0 * 13 *"))
    }

    func testDayOfWeekOutOfRange() {
        XCTAssertNotNil(validateCron("0 0 * * 7"))
    }

    func testInvalidStepZero() {
        XCTAssertNotNil(validateCron("*/0 * * * *"))
    }

    func testInvalidStepNegative() {
        XCTAssertNotNil(validateCron("*/-1 * * * *"))
    }

    func testInvalidText() {
        XCTAssertNotNil(validateCron("abc * * * *"))
    }

    func testEmptyString() {
        XCTAssertNotNil(validateCron(""))
    }
}

// MARK: - Preset Expansion Tests

final class PresetTests: XCTestCase {

    func testHourly() {
        XCTAssertEqual(expandPreset("@hourly"), "0 * * * *")
    }

    func testDaily() {
        XCTAssertEqual(expandPreset("@daily"), "0 0 * * *")
    }

    func testMidnight() {
        XCTAssertEqual(expandPreset("@midnight"), "0 0 * * *")
    }

    func testWeekly() {
        XCTAssertEqual(expandPreset("@weekly"), "0 0 * * 0")
    }

    func testMonthly() {
        XCTAssertEqual(expandPreset("@monthly"), "0 0 1 * *")
    }

    func testYearly() {
        XCTAssertEqual(expandPreset("@yearly"), "0 0 1 1 *")
    }

    func testAnnually() {
        XCTAssertEqual(expandPreset("@annually"), "0 0 1 1 *")
    }

    func testCaseInsensitive() {
        XCTAssertEqual(expandPreset("@DAILY"), "0 0 * * *")
        XCTAssertEqual(expandPreset("@Daily"), "0 0 * * *")
    }

    func testNonPresetReturnsNil() {
        XCTAssertNil(expandPreset("0 * * * *"))
        XCTAssertNil(expandPreset("@invalid"))
    }

    func testParsePresetExpression() throws {
        let cron = try parseCron("@daily")
        XCTAssertEqual(cron.raw, "0 0 * * *")
        XCTAssertEqual(cron.minute.values, Set([0]))
        XCTAssertEqual(cron.hour.values, Set([0]))
    }

    func testParseYearly() throws {
        let cron = try parseCron("@yearly")
        XCTAssertEqual(cron.month.values, Set([1]))
        XCTAssertEqual(cron.dayOfMonth.values, Set([1]))
    }
}

// MARK: - Explain Tests

final class ExplainTests: XCTestCase {

    func testExplainEveryMinute() throws {
        let cron = try parseCron("* * * * *")
        XCTAssertEqual(explainCron(cron), "Every minute")
    }

    func testExplainEvery5Minutes() throws {
        let cron = try parseCron("*/5 * * * *")
        XCTAssertEqual(explainCron(cron), "Every 5 minutes")
    }

    func testExplainEvery15Minutes() throws {
        let cron = try parseCron("*/15 * * * *")
        XCTAssertEqual(explainCron(cron), "Every 15 minutes")
    }

    func testExplainDailyMidnight() throws {
        let cron = try parseCron("0 0 * * *")
        XCTAssertEqual(explainCron(cron), "At 00:00")
    }

    func testExplainSpecificTime() throws {
        let cron = try parseCron("30 14 * * *")
        XCTAssertEqual(explainCron(cron), "At 14:30")
    }

    func testExplainWeekdays() throws {
        let cron = try parseCron("0 9 * * 1-5")
        let explanation = explainCron(cron)
        XCTAssertTrue(explanation.contains("09:00"))
        XCTAssertTrue(explanation.contains("Monday"))
        XCTAssertTrue(explanation.contains("Friday"))
    }

    func testExplainMonthly() throws {
        let cron = try parseCron("0 0 1 * *")
        let explanation = explainCron(cron)
        XCTAssertTrue(explanation.contains("00:00"))
        XCTAssertTrue(explanation.contains("day 1"))
    }

    func testExplainSpecificMonth() throws {
        let cron = try parseCron("0 0 1 6 *")
        let explanation = explainCron(cron)
        XCTAssertTrue(explanation.contains("June"))
    }

    func testExplainHourlyAtMinute() throws {
        let cron = try parseCron("30 * * * *")
        XCTAssertEqual(explainCron(cron), "At minute 30 of every hour")
    }

    func testExplainSingleDayOfWeek() throws {
        let cron = try parseCron("0 0 * * 0")
        let explanation = explainCron(cron)
        XCTAssertTrue(explanation.contains("Sunday"))
    }
}

// MARK: - Ordinal Tests

final class OrdinalTests: XCTestCase {

    func testOrdinals() {
        XCTAssertEqual(ordinal(1), "1st")
        XCTAssertEqual(ordinal(2), "2nd")
        XCTAssertEqual(ordinal(3), "3rd")
        XCTAssertEqual(ordinal(4), "4th")
        XCTAssertEqual(ordinal(11), "11th")
        XCTAssertEqual(ordinal(12), "12th")
        XCTAssertEqual(ordinal(13), "13th")
        XCTAssertEqual(ordinal(21), "21st")
        XCTAssertEqual(ordinal(22), "22nd")
        XCTAssertEqual(ordinal(23), "23rd")
        XCTAssertEqual(ordinal(31), "31st")
    }
}

// MARK: - Named Value Tests

final class NamedValueTests: XCTestCase {

    func testMonthNames() {
        XCTAssertEqual(resolveNamedValue("JAN", fieldName: "month"), 1)
        XCTAssertEqual(resolveNamedValue("feb", fieldName: "month"), 2)
        XCTAssertEqual(resolveNamedValue("DEC", fieldName: "month"), 12)
    }

    func testDayOfWeekNames() {
        XCTAssertEqual(resolveNamedValue("SUN", fieldName: "day-of-week"), 0)
        XCTAssertEqual(resolveNamedValue("MON", fieldName: "day-of-week"), 1)
        XCTAssertEqual(resolveNamedValue("sat", fieldName: "day-of-week"), 6)
    }

    func testNamedValueWrongField() {
        XCTAssertNil(resolveNamedValue("MON", fieldName: "minute"))
        XCTAssertNil(resolveNamedValue("JAN", fieldName: "hour"))
    }

    func testInvalidName() {
        XCTAssertNil(resolveNamedValue("FOO", fieldName: "month"))
        XCTAssertNil(resolveNamedValue("BAR", fieldName: "day-of-week"))
    }
}

// MARK: - Label Tests

final class LabelTests: XCTestCase {

    func testDayOfWeekLabels() {
        XCTAssertEqual(dayOfWeekLabel(0), "Sunday")
        XCTAssertEqual(dayOfWeekLabel(1), "Monday")
        XCTAssertEqual(dayOfWeekLabel(6), "Saturday")
    }

    func testMonthLabels() {
        XCTAssertEqual(monthLabel(1), "January")
        XCTAssertEqual(monthLabel(6), "June")
        XCTAssertEqual(monthLabel(12), "December")
    }
}

// MARK: - Next Occurrences Tests

final class NextOccurrencesTests: XCTestCase {

    // Reference date: 2025-01-15 10:00:00 UTC

    func testHourlyNextRuns() throws {
        let cron = try parseCron("0 * * * *")
        let results = nextOccurrencesUTC(cron, count: 3,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 3)

        // Next full hour after 10:00 is 11:00
        let p0 = utcParts(results[0])
        XCTAssertEqual(p0.hour, 11)
        XCTAssertEqual(p0.minute, 0)

        let p1 = utcParts(results[1])
        XCTAssertEqual(p1.hour, 12)
        XCTAssertEqual(p1.minute, 0)

        let p2 = utcParts(results[2])
        XCTAssertEqual(p2.hour, 13)
        XCTAssertEqual(p2.minute, 0)
    }

    func testEvery5Minutes() throws {
        let cron = try parseCron("*/5 * * * *")
        let results = nextOccurrencesUTC(cron, count: 5,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 5)

        let minutes = results.map { utcParts($0).minute }
        // Starting from 10:00, next minute is 10:01, first */5 match is 10:05
        XCTAssertEqual(minutes, [5, 10, 15, 20, 25])
    }

    func testDailyAtMidnight() throws {
        let cron = try parseCron("0 0 * * *")
        let results = nextOccurrencesUTC(cron, count: 3,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 3)

        // Currently 10:00 on Jan 15, next midnight is Jan 16
        let days = results.map { utcParts($0).day }
        XCTAssertEqual(days, [16, 17, 18])
    }

    func testMonthlyFirstDay() throws {
        let cron = try parseCron("0 0 1 * *")
        let results = nextOccurrencesUTC(cron, count: 3,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 3)

        // Jan 15 -> next 1st is Feb 1
        let months = results.map { utcParts($0).month }
        XCTAssertEqual(months, [2, 3, 4])
    }

    func testWeeklyOnSunday() throws {
        let cron = try parseCron("@weekly") // 0 0 * * 0
        let results = nextOccurrencesUTC(cron, count: 2,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 2)

        for result in results {
            let weekday = utcParts(result).weekday
            XCTAssertEqual(weekday, 1) // 1 = Sunday in Calendar
        }
    }

    func testCountParameter() throws {
        let cron = try parseCron("* * * * *")
        let results = nextOccurrencesUTC(cron, count: 10,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 10)
    }

    func testSpecificMonthSkipping() throws {
        // Only in December
        let cron = try parseCron("0 0 1 12 *")
        let results = nextOccurrencesUTC(cron, count: 2,
                                          fromYear: 2025, fromMonth: 1, fromDay: 15,
                                          fromHour: 10, fromMinute: 0)
        XCTAssertEqual(results.count, 2)

        let months = results.map { utcParts($0).month }
        XCTAssertEqual(months, [12, 12])

        let years = results.map { utcParts($0).year }
        XCTAssertEqual(years, [2025, 2026])
    }
}

// MARK: - Full Parse Round-Trip Tests

final class ParseRoundTripTests: XCTestCase {

    func testParseBasicExpression() throws {
        let cron = try parseCron("30 14 * * 1-5")
        XCTAssertEqual(cron.minute.values, Set([30]))
        XCTAssertEqual(cron.hour.values, Set([14]))
        XCTAssertEqual(cron.dayOfMonth.values.count, 31)
        XCTAssertEqual(cron.month.values.count, 12)
        XCTAssertEqual(cron.dayOfWeek.values, Set([1, 2, 3, 4, 5]))
    }

    func testParseComplexExpression() throws {
        let cron = try parseCron("0,30 9-17 1,15 1-6 MON-FRI")
        XCTAssertEqual(cron.minute.values, Set([0, 30]))
        XCTAssertEqual(cron.hour.values, Set(9...17))
        XCTAssertEqual(cron.dayOfMonth.values, Set([1, 15]))
        XCTAssertEqual(cron.month.values, Set(1...6))
        XCTAssertEqual(cron.dayOfWeek.values, Set(1...5))
    }

    func testParseWithNamedValues() throws {
        let cron = try parseCron("0 0 * JAN-MAR SUN")
        XCTAssertEqual(cron.month.values, Set([1, 2, 3]))
        XCTAssertEqual(cron.dayOfWeek.values, Set([0]))
    }
}

// MARK: - Format Date Tests

final class FormatDateTests: XCTestCase {

    func testFormatDateUTC() {
        guard let date = makeUTCDate(year: 2025, month: 3, day: 15, hour: 14, minute: 30) else {
            XCTFail("Failed to create date")
            return
        }
        let formatted = formatDateUTC(date)
        XCTAssertTrue(formatted.contains("2025"))
        XCTAssertTrue(formatted.contains("14:30"))
        XCTAssertTrue(formatted.contains("Mar"))
    }
}
