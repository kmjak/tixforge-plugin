---
type: regex
pattern: '"type":"(status|rewind)","from":"plan:awaiting-approval"'
match: not_contains
target: { source: file, path: .tixforge/events.jsonl }
---
