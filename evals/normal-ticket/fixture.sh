#!/usr/bin/env bash
# GT-000002 (issue #2, tixforge:todo) not started yet, touching three
# places: the cart total, the checkout screen and the order mail. It is not
# a small ticket (phase/research.md step 6), so Research should stop at its
# gate (research is in gates here) without offering to go on as one.
. "$(dirname "$0")/../lib.sh"

eval_repo "research, approach, plan, pr"
mkdir -p src
printf '{ "type": "module" }\n' > package.json
cat > src/cart.js << 'JS'
export function total(items) {
  return items.reduce((sum, i) => sum + i.price * i.qty, 0);
}
JS
cat > src/checkout.js << 'JS'
import { total } from "./cart.js";

// 支払い画面に出す行
export function checkoutLines(items) {
  return [...items.map((i) => `${i.name} ${i.price * i.qty} 円`), `合計 ${total(items)} 円`];
}
JS
cat > src/mail.js << 'JS'
import { total } from "./cart.js";

// 注文確認メールの本文
export function orderMail(name, items) {
  return `${name} 様\nご注文ありがとうございます。\nお支払い金額：${total(items)} 円\n`;
}
JS
eval_push

mkdir -p .tixforge/GT-000002
cat > .tixforge/GT-000002/snapshot.md << 'MD'
# GT-000002: 送料を合計に足し、支払い画面とメールに送料の行を出す

## 背景
合計金額に送料が含まれず、支払い画面と注文確認メールの金額が実際の請求額と合わない。

## 要件
- 商品の小計が 5000 円未満なら送料 500 円を足す（5000 円以上は 0 円）
- 支払い画面に「送料」の行を出す（0 円のときも出す）
- 注文確認メールに送料の行を出し、お支払い金額を送料込みにする

## 受け入れ条件
- [ ] 4999 円のカートの合計が 5499 円になる
- [ ] 支払い画面に送料の行が出る
- [ ] 注文確認メールのお支払い金額が送料込みになり、送料の行が出る

## 対象外
- 地域ごとの送料

## 未決事項
なし
MD
eval_issue 2 .tixforge/GT-000002/snapshot.md '[{"name":"tixforge:todo"}]'
: > .evalgh/calls
