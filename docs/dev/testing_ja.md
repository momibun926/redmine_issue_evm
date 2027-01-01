# テスト

プラグインのテストの動かし方と、テストの足し方を、初めて動かす人向けにまとめます。プルリクエストの決まりは [CONTRIBUTING](../../CONTRIBUTING_ja.md)、コードのつくりは [アーキテクチャ](architecture_ja.md) を見てください。

[English](testing.md)

* [1. 必要なもの](#1-必要なもの)
* [2. テスト用データベースの準備（初回だけ）](#2-テスト用データベースの準備初回だけ)
* [3. テストを動かす](#3-テストを動かす)
* [4. テストの場所](#4-テストの場所)
* [5. 共通のヘルパー](#5-共通のヘルパー)
* [6. テストの書き方](#6-テストの書き方)
* [7. GitHub Actions が失敗したとき](#7-github-actions-が失敗したとき)

## 1. 必要なもの

* Redmine 7.0 のソース（GitHub Actions は Redmine 7.0.4、Ruby 4.0、PostgreSQL と MySQL）
* その Redmine の `plugins/redmine_issue_evm` に置いたプラグイン
* テスト用のデータベース。GitHub Actions は PostgreSQL と MySQL ですが、手元なら SQLite で十分です

テストは Redmine のテスト環境のもの（Minitest、`ActiveSupport::TestCase`、`Redmine::ControllerTest`、Redmine のフィクスチャ）なので、いつも **Redmine のフォルダ** で実行します。プラグインのフォルダでは動きません。

## 2. テスト用データベースの準備（初回だけ）

1. Redmine の `config/database.yml` に `test` のデータベースを足します。SQLite なら、たとえば次のとおりです。

   ```yaml
   test:
     adapter: sqlite3
     database: db/redmine_test.sqlite3
   ```

2. test グループ **も含めて** gem を入れます（`BUNDLE_WITHOUT=test` を付けない）。

   ```bash
   bundle install
   ```

3. Redmine とプラグインのテーブルを作ります。

   ```bash
   bundle exec rake generate_secret_token
   RAILS_ENV=test bundle exec rake db:create db:migrate redmine:plugins:migrate
   ```

あとのバージョンでプラグインにマイグレーションが増えたら、`RAILS_ENV=test` で `redmine:plugins:migrate` をもう一度実行します。

## 3. テストを動かす

全部（GitHub Actions と同じ方法。数分かかります）:

```bash
RAILS_ENV=test bundle exec ruby -Itest -e 'Dir["plugins/redmine_issue_evm/test/**/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
```

`RAILS_ENV=test bundle exec rails test plugins/redmine_issue_evm/test` や `bundle exec rake redmine:plugins:test NAME=redmine_issue_evm` でも動きます。

1ファイルだけ:

```bash
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb
```

ファイルの中の1つのテストだけ（名前で。スラッシュで囲むと名前の一部で）:

```bash
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb -n test_today_value_is_the_cumulative_pv_on_the_basis_date
RAILS_ENV=test bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/lib/calculate_pv_test.rb -n "/state/"
```

GitHub Actions では、RuboCop、`bin/rails zeitwerk:check`、実際のブラウザーでの確認（`test/system/evm_pages_check.rb`。Google Chrome が必要）も動きます。実行方法は [CONTRIBUTING](../../CONTRIBUTING_ja.md#コーディング規約) を見てください。

GitHub Actions は、環境変数 `PARALLEL_WORKERS=4` を付けて、4つのプロセスで並列に実行します。手元でも付けられます（Rails がプロセスごとのテスト用データベースを作るので、データベースのユーザーに作成の権限が要ります）。CPU が1つのマシンでは速くなりません。

1つの SQLite のデータベースで、2つのテストを同時に流さないでください（同じデータベースを使います）。

## 4. テストの場所

| フォルダ | 何をテストするか | 基底クラス |
| --- | --- | --- |
| `test/unit/lib/` | EVMの計算（`CalculatePv`、`CalculateEv`、`CalculateAc`、`CalculateEvm`）、作業日、グラフ、クエリ（`IssueDataFetcher`）、隠れた遅れ・超過など、`lib/` のモジュール | `ActiveSupport::TestCase` |
| `test/unit/helpers/` | ビューのヘルパー | `ActionView::TestCase`、`ActiveSupport::TestCase` |
| `test/unit/` | モデル、言語ファイル（`locales_test.rb`）、権限、インデックス、プロジェクトの削除 | `ActiveSupport::TestCase` |
| `test/functional/` | コントローラと画面。画面に何が出るか、パラメータ、権限、リンク | `Redmine::ControllerTest` |
| `test/integration/` | 画面の行き来。`api/` は REST API（`/projects/:id/evms.json`・`.xml`） | `Redmine::IntegrationTest`、`Redmine::ApiTest::Base` |

実行されるのは、名前が `_test.rb` で終わるファイルだけです。下のヘルパーは別の名前です。

## 5. 共通のヘルパー

| ファイル | 何があるか |
| --- | --- |
| `test/test_helper.rb` | Redmine の `test/test_helper.rb` を読み込みます。すべてのテストファイルが（直接か、ヘルパー経由で）読みます。プラグインのテストでは、時間を短くするために通知メールを止めます（`Setting.notified_events = []`）。メールを確かめるテストは、テストの中で `notified_events` を設定します。 |
| `test/unit/lib/evm_calculation_test_helper.rb` | `FakeIssue` と `FakeJournal`。チケットと進捗率の変更の代わりになる、ただの Ruby のオブジェクトで、データベースなしで計算をテストできます。`CalculateEv` に prepend したモジュールが、履歴をこれらから読ませます。 `EvmCalculationBuilder` は、それらから `CalculateEvm` を作ります（`build_evm`）。 |
| `test/functional/evm_functional_test_helper.rb` | `EvmFunctionalTestSupport`。画面に必要なフィクスチャ、`sign_in_as_project_member`（プラグインの全権限を持つユーザー2）、**日付が固定の** プロジェクトを作る `create_evm_scenario_project`。 |
| `test/integration/api/evms_api_test_helper.rb` | `EvmsApiTestSupport`。設定ありのシナリオのプロジェクトと、REST API の期待値。 |
| `test/unit/lib/issue_data_fetcher_scenario.rb` | クエリのテスト用のチケット。数えるものと数えないもの（期日なし、期日のないバージョン、開始日なし）、親子、サブプロジェクト、関係のないプロジェクト。 |
| `test/unit/evm_plugin_records_helper.rb` | プロジェクトのプラグインのレコードを作り、数えます（プロジェクトの削除と掃除のテスト用）。 |

画面のテストの多くが使う、`create_evm_scenario_project` のプロジェクト:

| | 計画 | 進捗 | 作業時間 |
| --- | --- | --- | --- |
| チケット1 | 2026-01-05（月）〜 01-09（金）、40 h | 01-07 に 50% | 01-06 に 8 h、01-07 に 8 h |
| チケット2 | 2026-01-12（月）〜 01-16（金）、20 h | 01-14 に終了 | 01-13 に 4 h |

基準日 2026-01-08（木）、ベースラインなしで、BAC 60 h、PV 32 h、EV 20 h、AC 16 h です。

## 6. テストの書き方

* **変更を確かめられる、いちばん低い層を選びます。**
  * 計算（式、日数、グラフの系列） → `test/unit/lib/` で `FakeIssue` を使う。速く、レコードが要りません。
  * データベースからどのチケット・時間を読むか → `test/unit/lib/` で本物のレコードを使う（`issue_data_fetcher_test.rb`、`calculate_evm_queries_test.rb` を参照）。
  * 画面に何が出るか、パラメータ、権限 → `test/functional/` で `EvmFunctionalTestSupport` を使う。
  * REST API → `test/integration/api/`。
  * 日を追ってチケットが変わるときの値の動き（進捗、計画変更、再オープン） → `test/functional/evms_controller_state_change_scenario_test.rb`。日付を進めながらチケットを更新するテストです。シナリオはここに足します。
* **日付を固定します。** Redmine のフィクスチャの日付は今日からの相対なので、EVM の値には使いません。シナリオのプロジェクト（か、日付を固定したチケット）を使い、時刻を止めます。

  ```ruby
  travel_to Time.utc(2026, 1, 8, 12, 0, 0) do
    get :index, params: { project_id: @project.id }
  end
  ```

  または、基準日をパラメータで渡します（`basis_date: "2026-01-08"`）。
* **作業日と祝日。** Redmine の休業日は `with_settings(non_working_week_days: %w[6 7]) { ... }` で変えます。祝日はプロセス全体でキャッシュしているので、`Holidays.on` を差し替えるテストは、`setup` と `teardown` で `EvmWorkingDays.clear_holiday_cache!` を呼びます（`evm_working_days_test.rb` を参照）。
* **画面に新しい文言を出すとき。** すべての言語ファイルにキーを足すと、`locales_test.rb` が確かめます。functional のテストでは、英語の文ではなく `l(:キー)` で文言を確かめます。
* **テストの名前は、確かめることを文で書きます。** 例: `test_state_is_overdue_once_basis_date_passes_due_date`
* **期待する数値は、テストに直接書きます。** どう求めたかをコメントに書きます（例: `# 2.0/day for Jan 1-3 (6.0) + 2.0 on Jan 3 (2.0)`）。テストするコードで期待値を計算しないでください。

## 7. GitHub Actions が失敗したとき

1. リポジトリの **Actions** タブ → 失敗した実行 → 失敗したステップ（RuboCop、Autoload check、Tests）を開きます。
2. テストなら、ログにファイル、テスト、行が出ます。そのファイルを手元で動かし（[3](#3-テストを動かす) を参照）、直して、もう一度 push します。
3. 同じタブから、手で実行することもできます（**Run workflow**）。
