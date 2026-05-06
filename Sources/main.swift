import Foundation
import CronLib

// MARK: - Usage

func printUsage() {
    print("""
    fledge-plugin-cron -- Parse, explain, and validate cron expressions

    USAGE:
        fledge cron <command> [arguments]

    COMMANDS:
        explain <expr>             Explain a cron expression in plain English
        next <expr> [--count N]    Show next N fire times (default: 5)
        validate <expr>            Check if a cron expression is valid
        presets                    List common cron presets

    EXAMPLES:
        fledge cron explain "*/15 * * * *"
        fledge cron explain "0 9 * * MON-FRI"
        fledge cron next "0 * * * *" --count 3
        fledge cron validate "0 5 * * 1"
        fledge cron presets

    CRON FORMAT:
        \u{250c}\u{2500}\u{2500}\u{2500} minute (0-59)
        \u{2502} \u{250c}\u{2500}\u{2500}\u{2500} hour (0-23)
        \u{2502} \u{2502} \u{250c}\u{2500}\u{2500}\u{2500} day of month (1-31)
        \u{2502} \u{2502} \u{2502} \u{250c}\u{2500}\u{2500}\u{2500} month (1-12 or JAN-DEC)
        \u{2502} \u{2502} \u{2502} \u{2502} \u{250c}\u{2500}\u{2500}\u{2500} day of week (0-6 or SUN-SAT)
        * * * * *

    Supports: wildcards (*), ranges (1-5), lists (1,3,5), steps (*/5),
              named values (MON, JAN), and presets (@hourly, @daily, etc.)
    """)
}

// MARK: - Main

let args = Array(CommandLine.arguments.dropFirst())

guard !args.isEmpty else {
    printUsage()
    exit(0)
}

if args[0] == "--help" || args[0] == "-h" {
    printUsage()
    exit(0)
}

switch args[0] {
case "explain":
    guard args.count >= 2 else {
        print("Error: missing cron expression")
        print("Usage: fledge cron explain \"*/15 * * * *\"")
        exit(1)
    }
    let expr = args[1...].joined(separator: " ")
    do {
        let cron = try parseCron(expr)
        print(explainCron(cron))
    } catch {
        print("Error: \(error)")
        exit(1)
    }

case "next":
    guard args.count >= 2 else {
        print("Error: missing cron expression")
        print("Usage: fledge cron next \"0 * * * *\" [--count N]")
        exit(1)
    }

    var count = 5
    var exprParts: [String] = []

    var i = 1
    while i < args.count {
        if args[i] == "--count" && i + 1 < args.count {
            if let n = Int(args[i + 1]), n > 0 {
                count = n
            } else {
                print("Error: --count must be a positive integer")
                exit(1)
            }
            i += 2
        } else {
            exprParts.append(args[i])
            i += 1
        }
    }

    let expr = exprParts.joined(separator: " ")
    do {
        let cron = try parseCron(expr)
        let explanation = explainCron(cron)
        print("Schedule: \(explanation)")
        print("Next \(count) occurrence\(count == 1 ? "" : "s"):\n")
        let occurrences = nextOccurrences(cron, count: count)
        if occurrences.isEmpty {
            print("  No occurrences found within the next year.")
        } else {
            for (idx, date) in occurrences.enumerated() {
                print("  \(idx + 1). \(formatDate(date))")
            }
        }
    } catch {
        print("Error: \(error)")
        exit(1)
    }

case "validate":
    guard args.count >= 2 else {
        print("Error: missing cron expression")
        print("Usage: fledge cron validate \"0 5 * * 1\"")
        exit(1)
    }
    let expr = args[1...].joined(separator: " ")
    if let errorMsg = validateCron(expr) {
        print("Invalid: \(errorMsg)")
        exit(1)
    } else {
        do {
            let cron = try parseCron(expr)
            print("Valid: \(explainCron(cron))")
        } catch {
            // Should not happen since validateCron passed
            print("Invalid: \(error)")
            exit(1)
        }
    }

case "presets":
    print("Common cron presets:\n")
    for preset in presets {
        let alias = preset.alias.padding(toLength: 22, withPad: " ", startingAt: 0)
        let expr = preset.expression.padding(toLength: 16, withPad: " ", startingAt: 0)
        print("  \(alias) \(expr) \(preset.description)")
    }

default:
    print("Unknown command: \(args[0])")
    print("")
    printUsage()
    exit(1)
}
