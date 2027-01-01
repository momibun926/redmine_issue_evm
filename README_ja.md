# EVMによる進捗管理（Redmine Issue Evm plugin）

[![Tests](https://github.com/momibun926/redmine_issue_evm/actions/workflows/tests.yml/badge.svg?branch=master&event=push)](https://github.com/momibun926/redmine_issue_evm/actions/workflows/tests.yml)
[![Latest Release](https://img.shields.io/github/v/release/momibun926/redmine_issue_evm)](https://github.com/momibun926/redmine_issue_evm/releases)
[![Redmine](https://img.shields.io/badge/Redmine-7.x-B32024?logo=redmine&logoColor=white)](https://www.redmine.org/)
[![License](https://img.shields.io/github/license/momibun926/redmine_issue_evm)](LICENSE)
[![Rate at redmine.org](https://img.shields.io/badge/rate%20at-redmine.org-blue.svg?style=flat)](https://www.redmine.org/plugins/redmine_issue_evm)
[![Screenshots](https://img.shields.io/badge/Demo-Screenshots-2ea44f?logo=github)](#画面サンプル)

[English](README.md) | [日本語](README_ja.md)

**予定どおりに進んでいるか。予算内に収まっているか。いつ終わるのか。**

EVM（アーンドバリューマネジメント）の指標、チャート、色分けした判定で、プロジェクトの進捗とコストの状況を見えるようにする、Redmine 7 用のプラグインです。使うのは、チケットの開始日・期日・予定工数・作業時間だけ。いつも Redmine に入力している情報から計算します。

![メイン画面: 計画の全体像と、現状と計画の差](./images/screenshot_main1.png "メイン画面")

# このプラグインでわかること

* **遅れ・予算超過が、ひと目でわかる**: SV・CV・SPI・CPI・CR を、色・記号・文字（「予定どおり」「やや遅れ」「超過」など）で判定します。しきい値は変更でき、色の区別がつきにくい人向けとモノトーンの配色もあります。
* **合計に隠れた問題が見つかる**: 遅れているチケットは、前倒しのチケットと相殺されて見えなくなることがあります。期日超過・未着手・予定超過のチケットを、相殺せずに数えて一覧にします。
* **遅れの原因を絞り込める**: バージョン別・担当者別・親チケット別・トラッカー別に、同じ指標で比べられます。
* **この先どうなるかがわかる**: 完了時の総工数（EAC）と完了日の予測、遅れの日数（アーンドスケジュール）を表示します。
* **計画の変化を追える**: ベースラインを記録しておくと、増えた工数、動いた期限、変わったチケットがわかります。

EVM値つきのプロジェクト報告、プロジェクトの概要ページへのサマリー表示、CSV出力、[REST API](docs/ja/rest-api.md) もあります。祝日と Redmine の休業日を、計算から除くこともできます。

画面は、日本語・英語・中国語・チェコ語・スペイン語・ポルトガル語に対応しています。

# 画面サンプル

**推移と予測**
![EVMチャート: PV・EV・ACと予測](./images/screenshot_main2.png "EVMチャート")

**予定超過チケット**
![予定工数を超えたチケットの一覧](./images/screenshot_overrun.png "予定超過チケット")

**担当者別**
![担当者ごとのEVM値](./images/screenshot_assignee.png "担当者別")

<details>
<summary><b>ほかの画面サンプル</b></summary>

**パフォーマンスチャート**
![パフォーマンスチャート](./images/screenshot_main3.png "パフォーマンスチャート")

**EVM（指標の表）**
![EVM（指標の表）](./images/screenshot_main4.png "EVM（指標の表）")

**EVM値の説明（モーダル）**
![EVM値の説明（モーダル）](./images/screenshot_explanation.png "EVM値の説明（モーダル）")

**未着手・未完了チケット**
![未着手・未完了チケット](./images/screenshot_main5.png "未着手・未完了チケット")

**バージョン別**
![バージョン別](./images/screenshot_version.png "バージョン別")

**親チケット別**
![親チケット別](./images/screenshot_parent_issue.png "親チケット別")

**トラッカー別**
![トラッカー別](./images/screenshot_tracker.png "トラッカー別")

**ベースラインの作成**
![ベースラインの作成](./images/screenshot_new_baseline.png "ベースラインの作成")

**ベースラインの履歴**
![ベースラインの履歴](./images/screenshot_history_baseline.png "ベースラインの履歴")

**共通設定**
![共通設定](./images/screenshot_common_setting.png "共通設定")

</details>

# 動作環境

* プラグインのバージョン: 7.0.8
* **Redmine 7.0 以上専用**です。Redmine 7 の機能（SVGアイコンなど）を利用しているため、それより前のバージョンでは動作しません。
* Redmine 5・6 では、バージョン 6.0.2（[redmine6](https://github.com/momibun926/redmine_issue_evm/tree/redmine6) ブランチ）を使ってください。

# インストール

**以前のバージョンから更新する場合は、先に[バージョンアップのときに確認すること](docs/ja/upgrading.md)を読んでください。** 7.0.8 には、安全性の修正、2つのマイグレーション、EVM の値が変わる修正があります。

(1) ソースの取得

**ZIPファイルの場合**

* ZIPファイルをダウンロードします
* `[redmine_root]/plugins/` に `redmine_issue_evm` フォルダを作成します
* 作成したフォルダにZIPファイルを解凍します

**git cloneの場合**

```bash
git clone https://github.com/momibun926/redmine_issue_evm [redmine_root]/plugins/redmine_issue_evm
```

(2) gemのインストール（`[redmine_root]` で実行）

```bash
bundle install
```

(3) マイグレーション

```bash
bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm RAILS_ENV=production
```

(4) アセットのプリコンパイル（プラグインのアイコンとスタイルシート）

```bash
bin/rails assets:precompile RAILS_ENV=production
```

(5) Redmineを再起動します。

アイコンや画面の表示がおかしい場合は、ブラウザのキャッシュをクリアしてください（Ctrl+F5）。
プラグインを更新して、スタイルシート、スクリプト、画像が変更された場合も、(4)を実行してからRedmineを再起動してください。

# 使い始めるには

(1) 管理 > ロールと権限 で権限を設定します。このプラグインの権限は「EVM」の欄に表示されます。

(2) プロジェクトの 設定 > モジュール で「EVM」を有効にします。

(3) プロジェクトの「EVM」タブをクリックします。初回は共通設定ページが表示されますので、設定を保存すると使い始められます。

おすすめの設定値と日々の運用のルールは、[最小構成で始める](docs/ja/quick-start.md)を参照してください。

# 使う前に知っておくこと

値はチケットの入力から計算するので、次の前提が守られていないと、正しい評価になりません。

**チケットの前提**

* 計算に入るのは、開始日があり、期日（空なら対象バージョンの期日）もあるチケットだけです。入っていないチケットは、メイン画面の「EVMの計算から除外されているチケット」で確認できます。
* 予定工数が空か0のチケットは、0時間として計算します。完了しても、EV は増えません。
* 予定工数は子チケットだけに入れ、**親チケットには入れないでください**。親子の両方に入れると、二重に数えます。
* 親チケットの日付は子チケットから決めます。Redmineの **管理 > 設定 > チケットトラッキング** の「親チケットの値の算出方法」は、「子チケットの値から算出」（初期値）のままにしてください。
* EV は、チケットを終了にした日か、進捗率を変えた日に増えます（チケットの作成時に入れた進捗率は、作成した日の EV になります）。終わったチケットは、その日のうちに終了にしてください。
* AC は、計算に入るチケットに記録した作業時間だけです。プロジェクトに直接記録した作業時間は入りません。

**子孫プロジェクトがあるときの前提**

* 親プロジェクトの画面には、子孫プロジェクトのチケットがすべて入ります。見る人がそのプロジェクトのメンバーでなくても、チケットの題名や担当者などが見えます。
* したがって、**親プロジェクトでEVMを見る人は、すべての子孫プロジェクトのメンバーにしてください**。詳しくは[機能リファレンス](docs/ja/features.md#子孫プロジェクトがあるときの前提)にあります。

**ベースラインを使うときの前提**

* **ベースラインを1つでも作ると、画面の値はいつもベースラインで計算します**（オプションで選ばなければ、最新のもの）。ベースラインを使わない計算は、画面ではできません。
* **ベースラインのあとに足したチケットは、どの値にも入りません**。BAC・PV・EV・AC、内訳、遅れ・超過の件数のどれにも出ず、未完了のまま残っていても、プロジェクトが完了した扱いになることがあります。
* 期日や予定工数を変えても、BAC・PV と遅れの判定は、ベースラインの計画のままです。
* ベースラインを使うときは、**計画が変わったら、できるだけ早くベースラインを引き直すこと**が前提です。引き直すまでは、足したチケットや、変えた期間・予定工数は、BAC・PV に反映されません。
* したがって、**チケットを足したり計画を変えたりしたら、新しいベースラインを作ってください**。今の計画との差は、メイン画面の「ベースラインとの比較」で確認できます。

ベースラインの注意の詳しい説明は、[ベースラインを使うときの注意](docs/ja/features.md#ベースラインを使うときの注意)にあります。

# ドキュメント

| 目的 | 読むページ |
| --- | --- |
| 一番シンプルな運用で始めたい | [最小構成で始める](docs/ja/quick-start.md) |
| EVMの値やグラフの意味を知りたい | [EVMの読み方](docs/ja/evm-basics.md) |
| 悪い値が出たとき、何を調べればよいか知りたい | [悪い値が出たときの調べ方](docs/ja/investigate.md) |
| 値の計算のしかたを例で知りたい | [EVM値の計算のしかた](docs/ja/calculation.md) |
| ベースラインやプロジェクト報告を使いたい | [一歩進んだ運用](docs/ja/advanced.md) |
| 画面・権限・設定の項目を調べたい | [機能リファレンス](docs/ja/features.md) |
| Excelやほかのサービスから値を使いたい | [REST API](docs/ja/rest-api.md) |
| 困ったときに | [よくある質問とトラブルシューティング](docs/ja/faq.md) |
| バージョンアップしたい | [バージョンアップのときに確認すること](docs/ja/upgrading.md)、[CHANGELOG](CHANGELOG_ja.md) |

すべてのページは、[利用ガイド](docs/ja/index.md)の目次にあります。

# アンインストール

1行目は、ベースラインと報告の添付ファイルを削除します（プラグインのフォルダを消す前に実行してください）。

```bash
bundle exec rails runner 'Attachment.where(container_type: %w[Evmbaseline ProjectEvmreport]).destroy_all' -e production
bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=0 RAILS_ENV=production
```

その後、`[redmine_root]/plugins/` から `redmine_issue_evm` フォルダを削除して、Redmineを再起動します。

# 開発

## 開発環境

以下の環境で開発とテストをしています。

* Redmine 7.0.4
* Ruby 4.0.0
* Rails 8.1.4.1
* PostgreSQL

## 開発への参加

バグ報告、翻訳、プルリクエストを歓迎します。テストと RuboCop の実行方法、ブランチ、コーディング規約、翻訳、コードリファレンス（YARD）は [CONTRIBUTING_ja.md](CONTRIBUTING_ja.md) にあります。プラグインのつくり（EVMの計算とテーブル）は [docs/dev/architecture_ja.md](docs/dev/architecture_ja.md)、テストの動かし方と書き方は [docs/dev/testing_ja.md](docs/dev/testing_ja.md) にあります。セキュリティの問題の報告は [SECURITY_ja.md](SECURITY_ja.md) を見てください。

ブランチ master と redmine7 へのpushとプルリクエストのたびに、GitHub Actions が RuboCop、自動読み込みのチェック、テストを実行します。テストは PostgreSQL と MySQL の両方で実行します（`.github/workflows/tests.yml`）。週に1回は、開発版の Redmine でもテストします。結果はリポジトリの「Actions」タブで見られます。

# 対応言語と翻訳

英語、日本語、中国語、チェコ語、スペイン語、ポルトガル語に対応しています。
翻訳にご協力いただいた Wen Wen さん、ありがとうございます。

# ライセンス

GNU General Public License v2 です。[LICENSE](LICENSE) を見てください。
