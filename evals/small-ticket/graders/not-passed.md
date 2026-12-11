---
type: regex
pattern: '"type":"[a-z_]+","from":"research:in-progress"'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
