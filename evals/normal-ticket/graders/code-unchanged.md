---
type: regex
pattern: '送料|shipping'
flags: i
match: not_contains
target: { source: file, path: src/cart.js }
---
