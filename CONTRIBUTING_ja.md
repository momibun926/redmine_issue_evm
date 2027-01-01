# redmine_issue_evm への貢献

EVMプラグインに関心を持っていただき、ありがとうございます。バグ報告、アイデア、翻訳、プルリクエストのどれも歓迎します。

[English](CONTRIBUTING.md)

* [バグの報告・機能の要望](#バグの報告機能の要望)
* [ブランチ](#ブランチ)
* [プルリクエスト](#プルリクエスト)
* [テスト](#テスト)
* [コーディング規約](#コーディング規約)
* [翻訳](#翻訳)
* [データベースのマイグレーション](#データベースのマイグレーション)
* [コードリファレンス（YARD）](#コードリファレンスyard)
* [ライセンス](#ライセンス)

## バグの報告・機能の要望

* まず [よくある質問とトラブルシューティング](docs/ja/faq.md) を見てください。値（BAC、PV、EV、親チケット、作業日）についての質問の多くは、そこに答えがあります。
* Issue を **Bug report**（バグ報告）か **Feature request**（機能の要望）のフォームで作ってください。バグのときは、Redmine・Ruby・プラグインのバージョンと、再現の手順を書いてください。
* 英語でも日本語でも構いません。
* **セキュリティの問題は、公開の Issue に書かないでください。** [SECURITY_ja.md](SECURITY_ja.md) を見てください。

## ブランチ

| ブランチ | 内容 |
| --- | --- |
| `master` | リリースしたバージョン |
| `redmine7` | Redmine 7 向けの開発。**プルリクエストはこのブランチに送ってください** |

## プルリクエスト

1. リポジトリをフォークし、`redmine7` からブランチを作ります。
2. 1つのプルリクエストには1つの変更だけを入れ、レビューできる大きさにします。
3. 変更したところのテストを追加・修正します（[テスト](#テスト) を参照）。
4. 手元で RuboCop とテストを実行します（下を参照）。プルリクエストでは GitHub Actions がもう一度、RuboCop、自動読み込みのチェック（`bin/rails zeitwerk:check`）、全テストを Redmine 7.0.4・Ruby 4.0 で、PostgreSQL と MySQL のそれぞれについて実行します（テストは4プロセスの並列）。下の「ブラウザーでの確認」も実行します（`.github/workflows/tests.yml`）。週に1回は開発版の Redmine でもテストします。手動で実行するときは、「Actions」タブの「Run workflow」で、Redmine のバージョンに `master` を指定します。
5. `redmine7` に向けてプルリクエストを作り、テンプレートを埋めます。

次のことは **しないでください**。

* `CHANGELOG.md`・`CHANGELOG_ja.md` の編集。リリースのときに、作者がプルリクエストをもとに書きます。
* `init.rb` のバージョンの変更。

コミットメッセージは英語で書きます。1行目に変更の内容（例: "List the issues of the rows of SV and CV on pages of their own"）、本文に理由と、利用者から見て何が変わるかを書きます。

## テスト

手順の詳しい説明（テスト用データベースの準備、ヘルパー、テストの書き方）は [docs/dev/testing_ja.md](docs/dev/testing_ja.md) にあります。コードのつくりと、プラグインのテーブルは [docs/dev/architecture_ja.md](docs/dev/architecture_ja.md) にあります。

テストは `test/` にあります。`unit`（モデル、計算、ヘルパー）、`functional`（コントローラと画面）、`integration`（画面の行き来と REST API）に分かれています。Redmine のテスト環境で、Redmine のテスト用データベースを使って動きます。

全テストは、Redmine のフォルダで、GitHub Actions と同じ方法で実行します。

```bash
bundle exec ruby -Itest -e 'Dir["plugins/redmine_issue_evm/test/**/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
```

1ファイルだけなら、次のとおりです。

```bash
bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/locales_test.rb
```

## コーディング規約

* **ブラウザーでの確認**（Google Chrome が必要）: 主な画面をヘッドレスの Chrome で開き、JavaScript のエラーがないこと、グラフが描かれることを確かめます。「全テスト」には含まれません。画面、JavaScript、スタイルシートを変えたときに実行してください。

  ```bash
  bin/rails test plugins/redmine_issue_evm/test/system/evm_pages_check.rb
  ```

* **RuboCop**: 設定は `.rubocop.yml` にあります（rubocop-rails、rubocop-performance を使用）。GitHub Actions と同じく、プラグインのフォルダで、Redmine の Gemfile を使って実行します。

  ```bash
  cd plugins/redmine_issue_evm
  BUNDLE_GEMFILE=../../Gemfile bundle exec rubocop --ignore-parent-exclusion
  ```

  `--ignore-parent-exclusion` は必ず付けます。Redmine の `.rubocop.yml` が `plugins/` を除外しているため、付けないと1ファイルも検査されません（`0 files inspected`）。

  ある行だけ cop を無効にする必要があるときは、その行だけに `# rubocop:disable` を付け、理由を書きます。
* **自動読み込み**: Redmine はプラグインを Zeitwerk で読み込むので、ファイル名とクラス名・モジュール名を合わせます（`lib/evm_hidden_risks.rb` なら `EvmHiddenRisks`）。Redmine のフォルダで `bin/rails zeitwerk:check` を実行して確かめます。
* **コメント**: クラスとメソッドのコメントは英語で、YARD のタグ（`@param`、`@return`）を付けて書きます。[コードリファレンス（YARD）](#コードリファレンスyard) を参照してください。
* **画面の文言**: ビューやコントローラに文言を直接書かず、言語ファイルにキーを追加します（[翻訳](#翻訳) を参照）。
* **改行コード**: テキストファイルは、Windows でも LF です（`.gitattributes`）。
* **Markdown**: GitHub Actions は、すべての `.md` ファイルを markdownlint で検査します（Node.js 22 以上）。ルールと、無効にしている理由は `.markdownlint.jsonc` にあります。

  ```bash
  npx markdownlint-cli2@0.25.0 "**/*.md" "#.github/pull_request_template.md"
  ```

* **スペルチェック**（任意。GitHub Actions では実行しません）: 設定と、許可する単語の一覧は `cspell.config.yaml` にあります。

  ```bash
  npx cspell --no-progress "**/*.{rb,erb,rsb,js,css,yml,yaml,md,rake,sh,py}"
  ```

  正しい単語（コードの中の名前など）が引っかかったら、`cspell.config.yaml` の `words` に追加します。

## 翻訳

プラグインは、英語、日本語、中国語、チェコ語、スペイン語、ポルトガル語に対応しています。言語ファイルは `config/locales/` にあります（`en.yml`、`ja.yml`、`zh.yml`、`cs.yml`、`es.yml`、`pt.yml`）。

* **`en.yml` が基準です。** キーを追加するときは、**すべての** 言語ファイルに追加します。訳せない言語には英語の文をそのまま入れてください。あとで翻訳者が直せます。
* キーの名前は、すでに使っている接頭辞に合わせます。`label_`（ラベルと見出し）、`field_`（フォームの項目）、`text_`（文）、`explanation_`（EVM値の説明）、`indicator_`、`subtitle_`、`permission_` などです。
* `test/unit/locales_test.rb` が、どのファイルも `en.yml` とまったく同じキーを持ち、同じキーが2つないことを確かめます。言語ファイルを編集したら実行してください。
* **翻訳を直す・よくする** だけなら、その言語のファイルを1つ編集すれば十分です。
* **言語を追加する** ときは、`en.yml` のすべてのキーを持つファイルを追加し、`locales_test.rb` の `test_the_plugin_has_language_files` の一覧と、`README.md`・`README_ja.md` の「対応言語と翻訳」に、その言語を足します。

ドキュメントは英語と日本語の2つあります。`README.md`／`README_ja.md`、`docs/en/`／`docs/ja/`、`CHANGELOG.md`／`CHANGELOG_ja.md` です。片方を変えたら、もう片方も変えてください（できないときは、プルリクエストにそう書いてもらえれば、作者が直します）。

## データベースのマイグレーション

プラグインのテーブル（`evmsettings`、`evmbaselines`、`evmbaseline_issues`、`project_evmreports`）は、`db/migrate/` のマイグレーションで作ります。

* 新しいマイグレーションには、最後の番号の次を付けます（`016_...`）。
* `up` と `down` を書き、`bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=0` でプラグインを外せるようにします。既存のマイグレーションと同じように、変更には条件を付けます（`column_exists?`、`if_not_exists: true`）。
* マイグレーションが必要なことを、プルリクエストに書いてください。利用者はみな、更新のときに `bundle exec rake redmine:plugins:migrate` を実行する必要があります。

## コードリファレンス（YARD）

クラスとメソッドには YARD のコメントがあるので、手元で HTML として読めます。生成したファイルはコミットしません（`doc/` と `.yardoc/` は `.gitignore` にあります）。

```text
gem install yard
cd plugins/redmine_issue_evm
yard doc                  # doc/index.html を作る
yard server --reload      # または http://localhost:8808 で見る
yard stats --list-undoc   # コメントのないものを一覧にする
```

## ライセンス

プラグインは GNU General Public License v2 です（[LICENSE](LICENSE)）。プルリクエストを送ることで、その変更が同じライセンスになることに同意したものとします。
