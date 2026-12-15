# rex-orchestrate

Rex のタブにワーカーの Claude Code を立て、司令塔の Claude Code から並列で作業を進めるための設定一式。
新しい Mac でも、この手順で同じ環境を用意できる。

できること:

- 司令塔に「並列でやって」と頼むと、仕事を分けてワーカーのタブを立てる。ワーカーはそれぞれ自分の git worktree で作業する
- Rex のタブ名の先頭に状態が表示される（🟡 作業中 / 🔴 確認待ち / 🟢 完了）

## 1. 事前準備

1. [Rex](https://www.superlogical.com/) をインストールして起動する
2. Claude Code をインストールしてログインする（動作確認は 2.1.347）。インストール済みの場合は `claude update` で更新する
3. **Rex のターミナルで**次を実行し、すべてパスが表示されることを確認する

   ```sh
   which rex claude jq git
   ```

## 2. インストール

Rex のターミナルで実行する。

```sh
gh repo clone ashunar0/rex-orchestrate
cd rex-orchestrate
./install.sh
```

このリポジトリは private なので、ashunar0 のアカウントでアクセスできない Mac では、
GitHub の「Code → Download ZIP」でダウンロードしたものを渡し、展開したフォルダで `bash install.sh` を実行する。

`install.sh` が変更するもの:

| 場所 | 内容 |
|---|---|
| `~/.claude/skills/orchestrate/SKILL.md` | 司令塔の skill |
| `~/.claude/hooks/agent-status.sh` | タブ名に状態を表示するスクリプト |
| `~/.claude/settings.json` | 上のスクリプトを呼び出す hook を4つ追加。ほかの設定は変更しない |
| `~/.config/rex/init.lua` | ペイン操作のキー割り当て。既にファイルがある場合は変更しない |
| Rex 公式の skill と hook | `rex skill setup --agent claude` で追加 |

既存のファイルを変更する場合は、同じ場所に `.bak-日時` を付けたバックアップを残す。
終わったら、起動中の Claude Code をすべて再起動する。

## 3. 動作確認

1. 使うリポジトリのルートで `claude` を起動し、フォルダの信用確認を通す。**リポジトリごとに最初の1回だけ必要**で、通していないとワーカーの起動に失敗する
2. 何か1つ頼み、タブ名の先頭が 🟡 → 🟢 と変わることを確認する
3. 小さい仕事を2つ用意して、次のように頼む

   ```
   /orchestrate 〇〇の修正と、△△のテスト追加を並列でやって
   ```

4. 分担の表が出るので、確認して OK を出す。ワーカーのタブが立ち、終わると司令塔に結果が集まる

マージと push は自動では行わない。差分を見て自分で決める。

## Neovim も同じ環境にする場合

設定は [ashunar0/nvim-config](https://github.com/ashunar0/nvim-config) にある。README の「別の Mac で使う」の手順でインストールする。

## うまくいかないとき

| 症状 | 対処 |
|---|---|
| `rex が見つかりません` と表示される | Rex のターミナルで実行する |
| ワーカーのタブに `Workspace trust not yet accepted` と表示される | そのリポジトリで一度 `claude` を起動し、信用確認を通す |
| ワーカーのタブが 🔴 のまま進まない | そのタブを開いて、確認に答える。司令塔は代わりに許可しない |
| ワーカーへの依頼が承認待ちになる | 司令塔とワーカーの権限モードをそろえる |
| タブ名に絵文字が付かない | Claude Code を再起動し、`/hooks` に `agent-status.sh` があるか確認する |
| 同じ名前の worktree があると言われる | 前回の残り。`git worktree list` で確認し、不要なら削除する |

## 元に戻す

1. `~/.claude/settings.json` から、`agent-status.sh` を呼び出す hook を4つ削除する
2. `~/.claude/skills/orchestrate/` と `~/.claude/hooks/agent-status.sh` を削除する
3. `rex skill remove` を実行する
4. `install.sh` で配置した場合は、`~/.config/rex/init.lua` も削除する

## 更新するとき

`orchestrate` の skill は [ashunar0/claude-skills](https://github.com/ashunar0/claude-skills) を正とする。
skill や hook を変更したら、`files/` にコピーして push する。使う側では `git pull` してから `./install.sh` を再実行する。
