---
type: regex
pattern: '"to":"approach:awaiting-approval"'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
