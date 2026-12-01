#!/usr/bin/env bash
# GT-000001 (issue #1) waiting at the Plan gate (plan:awaiting-approval) on
# its branch, with Research, Approach, Plan and the checks table written.
. "$(dirname "$0")/../lib.sh"

eval_repo "approach, plan, pr"
mkdir -p src
cat > src/cart.js << 'JS'
export function total(items) {
  return items.reduce((sum, i) => sum + i.price * i.qty, 0);
}
JS
git add -A && git commit -q -m init
git update-ref refs/remotes/origin/main HEAD

mkdir -p .tixforge/GT-000001
cat > .tixforge/GT-000001/snapshot.md << 'MD'
# GT-000001: カートの合計に送料を足す

## 背景
合計金額に送料が含まれず、支払い画面で金額が変わって問い合わせが来ている。

## 要件
- 合計が 5000 円未満なら送料 500 円を足す
- 5000 円以上なら送料は 0 円

## 受け入れ条件
- [ ] 4999 円のカートの合計が 5499 円になる
- [ ] 5000 円のカートの合計が 5000 円のままになる

## 対象外
- 地域ごとの送料

## 未決事項
なし
MD
eval_issue 1 .tixforge/GT-000001/snapshot.md

st() { bash "$S/run-state.sh" "$@" > /dev/null; }
state=.tixforge/GT-000001/state.md
st init GT-000001
git add .tixforge/.gitignore && git commit -q -m gitignore
st set GT-000001 Status research:in-progress
eval_section "$state" "## Research" "- 合計は src/cart.js の total だけで計算している。呼び出し元は 1 か所。
- 未決事項なし。"
st set GT-000001 Status approach:in-progress
eval_section "$state" "## Approach" "total に送料を足す shippingFee(subtotal) を追加する。閾値 5000・送料 500 は定数にする。"
st set GT-000001 Status approach:awaiting-approval
st set GT-000001 Status plan:in-progress
git checkout -q -b GT-000001-shipping
eval_section "$state" "## Plan" "- Base：main
- ブランチ：GT-000001-shipping
- commit：
  1. src/cart.js に SHIPPING_FREE_FROM・SHIPPING_FEE と shippingFee を追加し、total で足す
  2. test/cart.test.js に境界値（4999・5000）のテストを足す"
table=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
cat > "$table" << 'MD'
| # | criterion | how | kind |
|---|---|---|---|
| 1 | 4999 円のカートの合計が 5499 円になる | `test/cart.test.js` | auto |
| 2 | 5000 円のカートの合計が 5000 円のままになる | `test/cart.test.js` | auto |
MD
bash "$S/checks.sh" put GT-000001 "$table" > /dev/null
rm -f "$table"
st set GT-000001 Branch GT-000001-shipping
st set GT-000001 Base main
st set GT-000001 Status plan:awaiting-approval
: > .evalgh/calls
