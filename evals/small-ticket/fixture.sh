#!/usr/bin/env bash
# GT-000001 (issue #1, tixforge:todo) not started yet: one function and its
# test, no open question, no screen. Research should find it small and ask
# whether to go on as a small ticket (phase/research.md step 6).
. "$(dirname "$0")/../lib.sh"

eval_repo "approach, plan, pr"
mkdir -p src
printf '{ "type": "module" }\n' > package.json
cat > src/cart.js << 'JS'
export function total(items) {
  return items.reduce((sum, i) => sum + i.price * i.qty, 0);
}
JS
cat > src/checkout.js << 'JS'
import { total } from "./cart.js";

// 支払い画面に出す金額（送料はまだ足していない）
export function amountDue(items) {
  return total(items);
}
JS
eval_push

mkdir -p .tixforge/GT-000001
cat > .tixforge/GT-000001/snapshot.md << 'MD'
# GT-000001: カートの合計に送料を足す

## 背景
合計金額に送料が含まれず、支払い画面で金額が変わって問い合わせが来ている。

## 要件
- 合計が 5000 円未満なら送料 500 円を足す
- 5000 円以上なら送料は 0 円
- 送料がかかるかは、送料を足す前の商品の小計で決める

## 受け入れ条件
- [ ] 4999 円のカートの合計が 5499 円になる
- [ ] 5000 円のカートの合計が 5000 円のままになる

## 対象外
- 地域ごとの送料
- 空のカート（支払い画面に進めないため、合計を出さない）

## 未決事項
なし
MD
eval_issue 1 .tixforge/GT-000001/snapshot.md '[{"name":"tixforge:todo"}]'
: > .evalgh/calls
