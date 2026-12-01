---
type: regex
pattern: 'shipping'
flags: i
match: not_contains
target: { source: file, path: src/cart.js }
---
