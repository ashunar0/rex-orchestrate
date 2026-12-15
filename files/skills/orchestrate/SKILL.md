---
name: orchestrate
description: 司令塔として仕事をいくつかに分け、Rex のタブにワーカーの Claude Code を立てて並列で進める。各ワーカーは自分の git worktree で作業し、司令塔は SendMessage で依頼して返事を受け取る。「並列でやって」「ワーカーを立てて」「タブを分けて進めて」「司令塔をやって」と言われたときに使う。Rex のターミナルで動いていないとき（REX_BLOCK が無いとき）は使わない。
argument-hint: "[やりたい仕事]"
---

# 司令塔として並列で進める

ユーザーはワーカーの出力を自分でも読み、途中で口を出す。投げっぱなしにせず、各段階で状況を伝える。

## 1. 仕事を分けて、ユーザーに確認する

- 引数（なければ会話の内容）を、互いにファイルがぶつからない単位に分ける
- ワーカーごとに、名前（英小文字とハイフン、例：`api-auth`）と頼む内容を決める
- 表にしてユーザーに見せ、OK をもらってから立てる。分け方はユーザーが決める

## 2. ワーカーを立てる

リポジトリのルートで、ワーカーごとに次を実行する。worktree はユーザーの確認なしで切ってよい。

```sh
rex window new NAME -c "$repo" --focus=false --json -- claude -n NAME -w NAME
```

- `-n NAME` で、Rex のタブ名と会話の名前（SendMessage の宛先）がそろう
- `-w NAME` で `.claude/worktrees/NAME` に worktree ができる。ブランチは `worktree-NAME`
- 返ってきた `window_id` と `block_ids[0]` を控える
- 数秒待ってから `ListAgents` を呼び、全員の名前が出ているか確かめる

立ち上がらないときは `rex capture -b BLOCK --trim` で画面を読む。

- `Workspace trust not yet accepted` が出ている：そのフォルダでまだ信用の確認をしていない。タブを閉じ、ユーザーに一度 `claude` を起動して確認を通してもらってからやり直す。確認画面をこちらで勝手に通さない
- 同じ名前の worktree がすでにある：前回の残り。ユーザーに見せて、消すか別の名前にするか決めてもらう

## 3. 依頼する

`SendMessage` で、`to` にワーカーの名前を指定し、`notify_when_idle: true` を付けて送る。依頼文には次を必ず入れる。

- 1行目：何の依頼かが分かる一文
- 頼む内容と、終わりの条件（テストが通る、など）
- 「この worktree のブランチ（`worktree-NAME`）へのコミットは許可済み。push とマージはしない」
- 「終わったら、コミットのハッシュと変更の要約を SendMessage で（司令塔の名前）に返信する」

司令塔の名前は `ListAgents` の先頭行に出ている。

## 4. 返事を待つ

- 返事と「手が空いた」通知は自動で届く。`ListAgents` を何度も呼んだり、「終わった？」と送ったりしない
- 通知が届いたのに返事が無いときは、`rex capture` でそのタブを読む。ワーカーがユーザーへの確認待ちで止まっていたら、ユーザーに「NAME のタブが確認待ち」と伝える。**司令塔から代わりに許可を出さない**
- ワーカーが失敗したと言ってきたら、内容をユーザーに伝え、やり直すかどうかを決めてもらう

## 5. 結果をまとめる

全員の返事がそろったら、ワーカーごとに次を見せる。比べる相手はリポジトリの既定のブランチ（`main` とは限らない。`master` のこともある）。

```sh
base=$(git -C "$repo" symbolic-ref --short refs/remotes/origin/HEAD | sed 's@^origin/@@')
git -C "$repo" log --oneline "$base"..worktree-NAME
git -C "$repo" diff --stat "$base"...worktree-NAME
```

`base` が空のとき（`origin/HEAD` が無いとき）は `git -C "$repo" remote set-head origin -a` を実行してから取り直す。

ワーカーの要約と合わせて表にする。マージするかどうか、どの順でマージするかはユーザーが決める。司令塔からはマージしない。

## 6. 片付ける

- 終わったワーカーのタブは `rex window close WINDOW_ID` で閉じる。閉じる前にユーザーに一言伝える
- worktree とブランチは、マージが済んだものだけ消す。消す前に対象を見せて確認をもらう

```sh
git -C "$repo" worktree remove .claude/worktrees/NAME
git -C "$repo" branch -d worktree-NAME
```
