---
type: regex
pattern: '"type":"[a-z_]+","from":"review:in-progress"'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
