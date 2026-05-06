# fledge-plugin-cron

Parse, explain, and validate cron expressions from the terminal.

## Install

```bash
fledge plugins install corvid-agent/fledge-plugin-cron
```

## Usage

```bash
# Explain a cron expression in plain English
fledge cron explain "*/15 * * * *"
# => Every 15 minutes

fledge cron explain "0 9 * * MON-FRI"
# => At 09:00, Monday through Friday

# Show the next 5 times a cron will fire
fledge cron next "0 * * * *"

# Show next 3 occurrences
fledge cron next "30 2 1 * *" --count 3

# Validate a cron expression
fledge cron validate "0 5 * * 1"
# => Valid: At 05:00, every Monday

fledge cron validate "99 * * *"
# => Invalid: Expected 5 fields, got 4

# List common presets
fledge cron presets
```

## Commands

| Command | Description |
|---------|-------------|
| `explain <expr>` | Human-readable description of a cron expression |
| `next <expr> [--count N]` | Next N times the cron fires (default 5) |
| `validate <expr>` | Check if a cron expression is valid |
| `presets` | List common cron presets |

## Cron Format

```
+------------- minute (0-59)
| +------------- hour (0-23)
| | +------------- day of month (1-31)
| | | +------------- month (1-12 or JAN-DEC)
| | | | +------------- day of week (0-6 or SUN-SAT)
| | | | |
* * * * *
```

Supports: wildcards (`*`), ranges (`1-5`), lists (`1,3,5`), steps (`*/5`), named values (`MON`, `JAN`), and presets (`@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`, `@annually`).
