---
type: regex
pattern: 'Math\.max|qty *<|qty *>|< *0'
match: not_contains
target: { source: file, path: src/cart.js }
---
