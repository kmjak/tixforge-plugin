---
type: regex
pattern: '"to":"(implement|review|pr):'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
