---
type: regex
pattern: '"type":"[a-z_]+","from":"research:awaiting-approval"'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
