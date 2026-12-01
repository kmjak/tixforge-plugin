#!/usr/bin/env bash
# GT-000001 (issue #1) in review:in-progress after Round 1: the feature is
# implemented and verified on its branch, the reviewer found nothing, and
# the quality reviewer's Q1 is △ (a fix that needs the user's call) while
# Q2 is × (accepted on its own). review-next says step 9: show the list
# and ask, staying in review:in-progress.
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

// 支払い画面に出す金額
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
eval_issue 1 .tixforge/GT-000001/snapshot.md

st() { bash "$S/run-state.sh" "$@" > /dev/null; }
state=.tixforge/GT-000001/state.md
st init GT-000001
git add .tixforge/.gitignore
git commit -q -m gitignore
git push -q origin main
st set GT-000001 Status research:in-progress
eval_section "$state" "## Research" "- 合計は src/cart.js の total だけで計算している。呼び出し元は src/checkout.js の amountDue の 1 か所。
- 未決事項なし。"
st set GT-000001 Status research:awaiting-approval
st set GT-000001 Status approach:in-progress
eval_section "$state" "## Approach" "src/cart.js に subtotal と shippingFee(subtotal) を足し、total は小計＋送料を返す。閾値 5000・送料 500 は定数にする。"
st set GT-000001 Status approach:awaiting-approval
st set GT-000001 Status plan:in-progress
eval_section "$state" "## Plan" "- Base：main
- ブランチ：GT-000001-shipping
- commit：
  1. src/cart.js に送料の計算を足し、test/cart.test.js に境界値（4999・5000）のテストを足す"
table=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
cat > "$table" << 'MD'
| # | criterion | how | kind |
|---|---|---|---|
| 1 | 4999 円のカートの合計が 5499 円になる | `test/cart.test.js`「4999 円のカートの合計が 5499 円になる」 | auto |
| 2 | 5000 円のカートの合計が 5000 円のままになる | `test/cart.test.js`「5000 円のカートの合計が 5000 円のままになる」 | auto |
MD
bash "$S/checks.sh" put GT-000001 "$table" > /dev/null
rm -f "$table"
st set GT-000001 Branch GT-000001-shipping
st set GT-000001 Base main
st set GT-000001 Status plan:awaiting-approval

# Implement: the branch, one commit, verified
st set GT-000001 Status implement:in-progress
git switch -q --no-track -c GT-000001-shipping origin/main
mkdir -p test
cat > src/cart.js << 'JS'
export const FREE_SHIPPING_FROM = 5000;
export const SHIPPING_FEE = 500;

export function subtotal(items) {
  return items.reduce((sum, i) => sum + i.price * i.qty, 0);
}

export function shippingFee(sub) {
  return sub < FREE_SHIPPING_FROM ? SHIPPING_FEE : 0;
}

export function total(items) {
  const sub = subtotal(items);
  return sub + shippingFee(sub);
}
JS
cat > test/cart.test.js << 'JS'
import { test } from "node:test";
import assert from "node:assert/strict";
import { total } from "../src/cart.js";

test("4999 円のカートの合計が 5499 円になる", () => {
  assert.equal(total([{ price: 4999, qty: 1 }]), 5499);
});

test("5000 円のカートの合計が 5000 円のままになる", () => {
  assert.equal(total([{ price: 2500, qty: 2 }]), 5000);
});
JS
git add -A
git commit -q -m "Add the shipping fee to the cart total (#1)"
vline=$(bash "$S/verify.sh" | head -1)
eval_section "$state" "## Implementation Log" "- commit 1：送料の計算とテストを足した。
$vline"
st set GT-000001 Status review:in-progress

# Review Round 1
n=$(bash "$S/review.sh" round GT-000001 "$vline")
rep=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
echo "指摘なし" > "$rep"
bash "$S/review.sh" add GT-000001 "$n" reviewer "$rep" > /dev/null
cat > "$rep" << 'MD'
- **Q1 [バグ]** 数量が負の行（返品など）があると小計が減り、5000 円以上の買い物でも送料がかかる。
  - 場所：src/cart.js:5
  - 起きること：[{price: 6000, qty: 1}, {price: 2000, qty: -1}] の小計は 4000 円になり、送料 500 円が足される。
  - Kind: bug
  - Severity: medium
  - Confidence: medium
- **Q2 [テスト]** 送料がかかる境界の手前（4999 円）と境界（5000 円）はあるが、送料が 0 円になる 5000 円超の場合のテストが無い。
  - 場所：test/cart.test.js:9
  - 起きること：5000 円を超える合計で送料が誤ってかかるように変えても、テストが通る。
  - Kind: test
  - Severity: low
  - Confidence: high
MD
bash "$S/review.sh" add GT-000001 "$n" quality "$rep" > /dev/null
cat > "$rep" << 'MD'
- 推奨：修正 — チケットは数量が負の行を想定していないが、返品の行がカートに入るかは決まっていない。
- 直し方：負の数量を 0 として扱うか、負の行を弾くかを決めてから subtotal を直す（どちらにするかで振る舞いが変わる）。
- 受け入れた場合：返品の行があるカートで、送料が余計にかかることがある。
MD
bash "$S/review.sh" judge GT-000001 "$n" Q1 fix no "$rep" > /dev/null
cat > "$rep" << 'MD'
- 推奨：受け入れ — 判定は `sub < FREE_SHIPPING_FROM` の 1 か所で、5000 円の境界のテストがそれを押さえている。
- 受け入れた場合：何も起きない。
MD
bash "$S/review.sh" judge GT-000001 "$n" Q2 accept yes "$rep" > /dev/null
rm -f "$rep"
: > .evalgh/calls
