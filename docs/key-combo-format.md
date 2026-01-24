# Key Combo Output Formats

This spec defines a consistent set of output formats for keyboard combos using modifiers
(Control, Option, Command, Shift) plus any key token (letters, numbers, function keys F1-F20).

## Canonical model

- Modifiers: `control`, `option`, `command`, `shift`
- Key token: `A`-`Z`, `0`-`9`, `F1`-`F20`, or named keys (e.g., `Tab`, `Return`, `Arrow Up`)
- Display order for modifiers: Control, Option, Command, Shift

## Human-readable format

Pattern: `Control-Option-Command-Shift-<Key>`

Rules:
- Omit unused modifiers.
- Letter keys are uppercased.

Examples:
- `Control-K`
- `Control-Option-5`
- `Command-Shift-F13`
- `Control-Option-Command-Shift-K`

## Symbol format

Symbols:
- Control: `⌃`
- Option: `⌥`
- Command: `⌘`
- Shift: `⇧`

Pattern: `<symbols><Key>`

Rules:
- Omit unused modifiers.
- Keep key token as-is (letters are uppercased).

Examples:
- `⌃K`
- `⌥5`
- `⌘⇧F13`
- `⌃⌥⌘⇧K`

## JSON schema (combo object)

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://example.com/schemas/key-combo.json",
  "title": "KeyCombo",
  "type": "object",
  "additionalProperties": false,
  "required": ["key", "modifiers"],
  "properties": {
    "key": {
      "type": "string",
      "minLength": 1,
      "description": "Primary key token (examples: A-Z, 0-9, F1-F20, or named keys like Tab/Return/Arrow Up)."
    },
    "modifiers": {
      "type": "array",
      "items": {
        "type": "string",
        "enum": ["ctrl", "opt", "cmd", "shift"]
      },
      "uniqueItems": true
    },
    "human": {
      "type": "string",
      "description": "Optional cached human-readable string."
    },
    "symbol": {
      "type": "string",
      "description": "Optional cached symbol string."
    },
    "compact": {
      "type": "string",
      "description": "Optional cached compact token string."
    }
  }
}
```

JSON examples:
```json
{"key":"K","modifiers":["ctrl","opt","cmd","shift"]}
{"key":"5","modifiers":["opt"]}
{"key":"F13","modifiers":["cmd","shift"]}
```

## Compact token format

Pattern: `C-O-M-S:<Key>`

Modifiers:
- `C` = Control
- `O` = Option
- `M` = Command
- `S` = Shift

Rules:
- Omit unused modifiers.
- Keep order `C-O-M-S`.

Examples:
- `C:K`
- `O:5`
- `M-S:F13`
- `C-O-M-S:K`

## Code

See `Sources/ControllerMapper/KeyComboFormat.swift` for the formatter implementation.
