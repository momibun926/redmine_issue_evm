# アーキテクチャ

プラグインのつくりをまとめます。Redmine へのつなぎ方、EVM値の計算のしかた、プラグインが追加するテーブルです。使い方は [利用ガイド](../ja/index.md)、各値の意味は [EVMの読み方](../ja/evm-basics.md) を見てください。

[English](architecture.md)

* [1. 全体像](#1-全体像)
* [2. Redmine へのつなぎ方](#2-redmine-へのつなぎ方)
* [3. フォルダ](#3-フォルダ)
* [4. EVMの計算](#4-evmの計算)
* [5. 画面とコントローラ](#5-画面とコントローラ)
* [6. データモデル](#6-データモデル)
* [7. 変更するときに見る場所](#7-変更するときに見る場所)

## 1. 全体像

プラグインは、Redmine のプロジェクトにすでにある情報から EVM（アーンドバリューマネジメント）を計算します。使うのは、チケットの **開始日・期日・予定工数**（期日がなければバージョンの期日）、履歴に残る **進捗率の変更**、チケットを **終了した日**、**作業時間** です。カスタムフィールドやほかの入力は要らないので、どの Redmine のプロジェクトでも同じ計算が使えます。値の単位はすべて時間です。

```mermaid
flowchart LR
  subgraph Redmine["Redmine のデータ（読むだけ）"]
    I["チケット"] --- J["履歴: 進捗率"]
    I --- T["作業時間"]
    I --- V["バージョン"]
  end
  subgraph Plugin["プラグインのテーブル"]
    S["evmsettings"]
    B["evmbaselines / evmbaseline_issues"]
    R["project_evmreports"]
  end
  Redmine --> C["EVMの計算<br/>lib/"]
  S --> C
  B --> C
  C --> P["画面・グラフ・CSV・REST API"]
  P -->|保存| B
  P -->|保存| R
```

## 2. Redmine へのつなぎ方

すべて `init.rb` で登録しています。

| 何を | どうやって |
| --- | --- |
| プロジェクトのモジュール `Issuevm` | `project_module :Issuevm`。モジュールを有効にしたプロジェクトでだけ、画面が使えます。 |
| 権限 | `view_evms`（EVMの画面。メンバーのみ）、`manage_evmbaselines`、`view_evmbaselines`、`manage_evmsettings`、`view_project_evmreports`、`manage_project_evmreports`。`view_` で始まる3つは `read: true`（終了したプロジェクトでも使える） |
| プロジェクトメニュー | EVMタブ（`menu :project_menu, :issuevm`）。`EvmsController#index` へ。 |
| 活動と検索 | ベースラインと報告を `Redmine::Activity.register`・`Redmine::Search.available_search_types` に登録（モデルの `acts_as_event`・`acts_as_activity_provider`・`acts_as_searchable`）。 |
| プロジェクトの削除 | `Project.include EvmProjectPatch`。プロジェクトと一緒に、プラグインのレコードを消します。 |
| 添付ファイル | ベースラインと報告のモデルに `EvmAttachable`（`acts_as_attachable`）。`init.rb` の `attachment_object_type` で本体の添付の画面に登録します。プレビューは `EvmAttachmentPreview`。 |
| ビューのフック | `EvmHookViewListener`。全ページにスタイルシートを、プロジェクトの概要ページに EVM 欄を足します（`view_projects_show_left`）。 |
| ルート | `config/routes.rb`。`projects/:project_id/` の下に、画面ごとに1つのリソース。ルートは画面にあるアクションの分だけ作ります（`only:`）。 |
| gem | `holidays`（地域の祝日）。`Gemfile` にあります。 |

## 3. フォルダ

| フォルダ | 中身 |
| --- | --- |
| `app/controllers` | 画面ごとに1つのコントローラ。`BaseevmController` がすべての親です。 |
| `app/helpers` | ビューのヘルパー。札、指標の判定、表、リンク。 |
| `app/models` | プラグインのテーブルの4つのモデル（[6](#6-データモデル) を参照）。 |
| `app/views` | ERB のビュー。`evms/index.api.rsb` が REST API です。 |
| `lib/` | **EVMの計算** とデータの読み込み。Zeitwerk で読み込みます（ファイル名＝定数名）。 |
| `lib/tasks` | rake タスク。削除されたプロジェクトのレコードの掃除、ベンチマーク。 |
| `assets/` | JavaScript（Redmine の Chart.js で描くグラフ。Stimulus のコントローラ）、CSS、アイコン。 |
| `config/locales` | 6つの言語（`en.yml` が基準）。 |
| `db/migrate` | プラグインのテーブルのマイグレーション。 |
| `test/` | `unit`、`functional`、`integration`。[テスト](testing_ja.md) を参照。 |
| `tools/` | ベンチマークとスクリーンショット。手で実行します（[tools/README.md](../../tools/README.md)）。 |

## 4. EVMの計算

ここがプラグインの核です。つくりは最初のバージョンから変わっていません。**PV・EV・AC のそれぞれを「日付 => その日の値」のハッシュにし、日付順の累計に直す。** どの指標も、その累計を基準日で読んで求めます。

### 4.1 リクエストの流れ

```mermaid
flowchart TD
  A["コントローラ<br/>BaseevmController#find_common_setting"] -->|Evmsetting| B["EvmSettingParamBuilder<br/>cfg_param: basis_date, etc_method,<br/>working_hours, exclude_holiday, region など"]
  A --> D["IssueDataFetcher<br/>evm_issues, evm_costs"]
  A --> E["BaselineDataFetcher<br/>project_baseline"]
  B --> F
  D --> F
  E --> F
  F["CalculateEvmLogic::CalculateEvm.new<br/>baselines, issues, costs, options"]
  F --> PV1["CalculatePv<br/>今のチケット"]
  F --> PV2["CalculatePv<br/>ベースラインのチケット（選んだとき）"]
  F --> EV["CalculateEv"]
  F --> AC["CalculateAc"]
  F --> IND["PerformanceIndicators<br/>CompletionForecast"]
  IND --> CH["ChartDataMaker"]
  IND --> OUT["ビュー / CSV / REST API"]
  CH --> OUT
```

* `ProjectEvmBuilder#build_project_evm` が、プロジェクトの `CalculateEvm` を作ります。メイン画面（`EvmsController`）と概要ページの欄（`EvmHookViewListener`）の両方がこれを使うので、同じ数字が出ます。
* 内訳画面（`EvmBreakdownController` と4つのサブクラス）は、バージョン・担当者・親チケット・トラッカーの項目ごとに、その項目のチケットから `CalculateEvm` を1つずつ作ります。

### 4.2 クラス

| クラス・モジュール | ファイル | 役割 |
| --- | --- | --- |
| `BaseCalculateEvm` | `lib/base_calculate_evm.rb` | PV・EV・AC の親。`daily`（日付 => 値）、`cumulative`（日付順の累計）、`cumulative_at`、`today_value`（基準日の値）。 |
| `CalculatePv` | `lib/calculate_pv.rb` | PV。各チケットの予定工数を、その作業日（開始日から期日まで。期日がなければバージョンの期日）に均等に割り振ります。BAC、SAC、基準日での計画の状態、AT も。 |
| `EvmEarnedSchedule` | `lib/evm_earned_schedule.rb` | ES。PV の累計から読み、1日の途中は補間します。`CalculatePv` に組み込み。 |
| `EvmPlanPeriod` | `lib/evm_plan_period.rb` | 計画に使うチケット（予定工数が 0 より大きいもの。1件もなければ全部）と、計画の開始日・期日。`CalculatePv` と `EvmPlanSummary` に組み込み。 |
| `EvmPlanSummary` | `lib/evm_plan_summary.rb` | PV を日付に割り振らずに求める、計画の開始日・期日と BAC（ベースラインの作成画面）。 |
| `CalculateEv` | `lib/calculate_ev.rb` | EV。進捗率が変わるたびに「予定工数 × 変化した分」を計上。終了したチケットは、終了した日に 100% になります。 |
| `EvIssueReader` | `lib/ev_issue_reader.rb` | 全チケットの進捗率の履歴を、1回のクエリで読みます。 |
| `EvDoneRatios` | `lib/ev_done_ratios.rb` | チケットの日付ごとの進捗率（作成したときの値と、その後の変更）。`CalculateEv` に組み込み。 |
| `CalculateAc` | `lib/calculate_ac.rb` | AC。日付ごとの作業時間。 |
| `CalculateEvmLogic::CalculateEvm` | `lib/calculate_evm_logic.rb` | PV（ベースラインか今のチケット）・EV・AC をまとめます。BAC、完了率、完了日。 |
| `PerformanceIndicators` | `lib/calculate_evm_logic/performance_indicators.rb` | SPI、CPI、CR、TCPI、ES、AT、TV、TPI。 |
| `CompletionForecast` | `lib/calculate_evm_logic/completion_forecast.rb` | ETC（ETCの計算方法による）、EAC、VAC、TEAC、TVAC、完了予想日。 |
| `CsvExport` | `lib/calculate_evm_logic/csv_export.rb` | 日付ごとの PV・EV・AC の CSV。 |
| `EvmWorkingDays` | `lib/evm_working_days.rb` | 作業日。設定で休日を除くとき、Redmine の休業日（曜日）と地域の祝日（`holidays` gem）を除きます。 |
| `EvmDayEnd` | `lib/evm_day_end.rb` | 基準日の最後の時刻（利用者のタイムゾーン）。終了したチケットと、チケットの変更の履歴を、ここまで数えます。 |
| `EvmHoursPrecision` | `lib/evm_hours_precision.rb` | 時間を比べる前の丸め（小数6桁）。小数を足した誤差だけを除きます。 |
| `ChartDataMaker` | `lib/chart_data_maker.rb`（＋ `chart_data_maker/`） | EVMチャートとパフォーマンスチャートの系列（`CalculateEvm` だけから作る純粋な関数）。 |
| `IssueDataFetcher` | `lib/issue_data_fetcher.rb`（＋ `issue_data_fetcher/`） | クエリ。対象のチケット、作業時間、内訳の一覧、件数、ベースラインとの差。 |
| `BaselineDataFetcher` | `lib/baseline_data_fetcher.rb` | ベースラインのチケット、選べるベースラインの一覧。 |
| `EvmSettingParamBuilder` | `lib/evm_setting_param_builder.rb` | `Evmsetting` → 計算と表示のオプション（`cfg_param`）。 |
| `EvmBaselineVariance` | `lib/evm_baseline_variance.rb` | BAC・期日・スケジュールが、ベースラインからどれだけ動いたか。 |
| `EvmHiddenRisks` | `lib/evm_hidden_risks.rb` | SV・CV の合計に隠れる、チケットごとの遅れと超過。 |
| `EvmHiddenRisks::IssuePlans`、`StatusHistory` | `lib/evm_hidden_risks/` | 判定に使う計画（ベースラインか今のチケット）と、基準日でのステータス（履歴から）。 |
| `EvmBaselinePlans` | `lib/evm_baseline_plans.rb` | 一覧の画面が比べる、チケットごとのベースラインの計画。 |
| `EvmVersionDueDates` | `lib/evm_version_due_dates.rb` | 期日が空のチケットが使う、対象バージョンの期日（1回のクエリ）。 |
| `EvmSpentHours` | `lib/evm_spent_hours.rb` | 基準日までの、チケットごとの作業時間（1回のクエリ）。 |
| `EvmIssueListValues` | `lib/evm_issue_list_values.rb` | チケットの一覧に出す、チケットごとの EV・AC とベースラインの計画。 |
| `EvmOrphanRecords` | `lib/evm_orphan_records.rb` | `EvmProjectPatch` より前に削除したプロジェクトのレコード。rake タスク（`orphans`）が数えて消します。 |

### 4.3 知っておきたい決まり

* **対象のチケット**: プロジェクトとそのサブプロジェクトのチケットのうち、開始日があり、期日か「期日のあるバージョン」があるもの（`IssueDataFetcher#evm_target_condition`）。それ以外は「除外されているチケット」の画面に出ます。
* **時間と日数**: 値はすべて時間で計算します。引数 `hours` を持つメソッドはその値で割るので、1日の基準時間（`working_hours`）を渡すと日数になります。
* **ベースライン**: ベースラインを使うとき、PV と BAC はベースラインのチケット（`evmbaseline_issues`）から計算します。EV と AC は、ベースラインにあるチケットのうち、今もプロジェクト（と子プロジェクト）にあるものを、今の開始日・期日がなくても数え、EV はベースラインの予定工数を使います。ベースラインがあるプロジェクトは、画面では必ずどれか（選んだもの、なければ最新）を使います。REST API では「使わない」も選べます。
* **親チケット**: 親自身の予定工数は、ほかのチケットと同じく BAC と PV に入りますが、子孫の予定工数は、親の EV には入りません（子孫が計上するため。7.0.4 から）。親自身の予定工数は、親自身の進捗率で EV になります（進捗率を子から算出する設定では、親の進捗率の履歴がないので、終了するまで EV になりません）。予定工数は末端のチケットに入れる前提で、親に入っているとメイン画面が警告します。
* **基準日**: すべて基準日（既定は今日。画面で指定もできる）で判定します。日付はユーザーのタイムゾーンで数えます。

## 5. 画面とコントローラ

| コントローラ | 画面 | 権限 |
| --- | --- | --- |
| `EvmsController` | メイン画面（CSV と REST API も） | `view_evms` |
| `EvmversionsController`、`EvmassigneesController`、`EvmparentissuesController`、`EvmtrackersController`（`EvmBreakdownController`） | バージョン別・担当者別・親チケット別・トラッカー別 | `view_evms` |
| `EvmincompletesController`、`EvmoverrunsController`（`EvmRiskIssuesController`） | 未着手・未完了チケット、予定超過チケット | `view_evms` |
| `EvmexcludesController` | EVMの計算から除外されているチケット | `view_evms` |
| `EvmparenthoursController` | 予定工数が入っている親チケット | `view_evms` |
| `EvmbaselinediffdetailsController` | ベースラインとの差異 | `view_evms` |
| `EvmbaselinesController` | ベースライン（一覧・新規・表示・編集） | `view_evmbaselines`、`manage_evmbaselines` |
| `EvmreportsController` | プロジェクト報告 | `view_project_evmreports`、`manage_project_evmreports` |
| `EvmsettingsController` | プロジェクトの共通設定 | `manage_evmsettings` |

`BaseevmController` が、すべての画面のためにプロジェクトを探し、共通設定（`@evm_setting`、`@cfg_param`）を読みます。画面どうしは `back_url` を受け渡し、「戻る」で開いた元の画面に戻れるようにしています（`EvmBackUrl`）。

## 6. データモデル

プラグインはテーブルを4つ追加します。**外部キー制約はありません。** 関連はモデルで宣言したもので、レコードは Rails が消します（`dependent:`）。

```mermaid
erDiagram
  projects ||--o| evmsettings : "共通設定"
  projects ||--o{ evmbaselines : "ベースライン"
  projects ||--o{ project_evmreports : "報告"
  evmbaselines ||--o{ evmbaseline_issues : "計画のコピー"
  issues ||..o{ evmbaseline_issues : "issue_id（IDだけ）"
  evmbaselines |o..o{ project_evmreports : "baseline_id（IDだけ）"
  users ||..o{ evmbaselines : "author_id"
  users ||..o{ project_evmreports : "author_id, update_user_id"
  users ||..o{ evmsettings : "user_id（最終更新者）"
```

実線はモデルで宣言した関連、点線はIDを持っているだけのものです。

### evmsettings: プロジェクトの共通設定

プロジェクトに1件です（`Evmsetting.find_by(project_id:)` で読みます。モデルの検証と `project_id` の一意の索引で保証しています。索引はマイグレーション 012）。EVMの画面に必要で、ないとメイン画面は設定画面へ移ります。

| 列 | 意味 |
| --- | --- |
| `project_id` | プロジェクト |
| `basis_hours` | 1日の基準時間（日数の表示に使う） |
| `etc_method` | ETCの計算方法。`method1`（BAC − EV）、`method2`（÷ CPI）、`method3`（÷ CR） |
| `view_forecast` | EVMチャートに予測の線を出す |
| `exclude_holidays`、`region` | 休業日と、その地域の祝日を除く |
| `threshold_spi`、`threshold_cpi`、`threshold_cr`、`threshold_sv`、`threshold_cv` | 「遅れ」のしきい値（SV・CV は時間で 0 以下。SV・CV が空ならモデルの既定値） |
| `caution_sv`、`caution_cv`、`caution_spi`、`caution_cpi`、`caution_cr` | 「注意」のしきい値（空ならモデルの既定値） |
| `color_scheme` | `standard`、`colorblind`、`mono` |
| `display_unit` | `hour` か `day` |
| `user_id`、`created_on`、`updated_on` | 最後に保存した人と日時 |

### evmbaselines: ベースライン（保存した計画）

| 列 | 意味 |
| --- | --- |
| `project_id` | プロジェクト |
| `subject`、`description` | 名前と説明 |
| `based_on` | 計画を保存した基準の日 |
| `author_id`、`created_on`、`updated_on` | 作った人と日時 |

### evmbaseline_issues: ベースラインのチケット

ベースラインを作った時点の、各チケットの計画のコピーです。ベースラインの PV と BAC は、この行から計算します。

| 列 | 意味 |
| --- | --- |
| `evmbaseline_id` | ベースライン |
| `issue_id` | コピー元のチケット |
| `start_date`、`due_date`、`estimated_hours` | その時点の計画 |
| `leaf` | その時点で子チケットがなかったか |

### project_evmreports: プロジェクト報告

| 列 | 意味 |
| --- | --- |
| `project_id`、`status_date` | プロジェクトと、報告の対象日 |
| `report_text` | 報告の本文 |
| `baseline_id` | 値の計算に使ったベースライン |
| `evm_bac`、`evm_pv`、`evm_ev`、`evm_ac`、`evm_sv`、`evm_cv` | `status_date` での値。報告と一緒に、`evm_unit` の単位で保存します |
| `evm_unit` | `hour` か `day`。報告を作成したときの共通設定の `display_unit`。7.0.6 以前の報告は日 |
| `author_id`、`update_user_id`、`created_on`、`updated_on` | 書いた人と、最後に変えた人 |

### レコードを削除したとき

| 削除したもの | どうなるか |
| --- | --- |
| プロジェクト | その設定、ベースライン（チケットも）、報告と、その添付ファイルが消えます（`EvmProjectPatch`）。このパッチより前に削除したプロジェクトのレコードは、`rake redmine_issue_evm:orphans:count`・`:delete` で数えて消せます（`lib/tasks/redmine_issue_evm.rake`）。 |
| 報告 | その添付ファイルが消えます。同じ基準日の報告に置き換えたときも同じです。 |
| ベースライン | その `evmbaseline_issues` と添付ファイルが消えます。それを使った報告には `baseline_id` が残り、何も指さなくなります（画面ではベースラインなしとして表示）。 |
| チケット | `evmbaseline_issues` の行は残ります。ベースラインは、その時点の計画のコピーだからです。 |
| ユーザー | プラグインのテーブルに ID が残ります。 |

## 7. 変更するときに見る場所

| したいこと | 見る場所 |
| --- | --- |
| 指標を追加・変更する | `lib/calculate_evm_logic/performance_indicators.rb` か `completion_forecast.rb`、ビューの `evms/_measure_evm.erb`・`_measure_es.erb`、REST API の `evms/index.api.rsb`、全言語ファイルの説明のキー `explanation_*`、[EVMの読み方](../ja/evm-basics.md) |
| 数えるチケットを変える | `IssueDataFetcher#evm_target_condition`（すべての画面が使う） |
| 日の数え方を変える | `EvmWorkingDays` |
| 内訳画面を追加する | `EvmBreakdownController` のサブクラス（`breakdown_param`、`selectable_options`、`evm_inputs_for` を実装）、ルート、`init.rb` の権限 |
| グラフを変える | `ChartDataMaker`（データ）と `assets/javascripts/evm_chart_controller.js`（描画） |
| 設定を追加する | マイグレーション（[CONTRIBUTING](../../CONTRIBUTING_ja.md#データベースのマイグレーション) を参照）、`Evmsetting`、`EvmsettingsController::PERMITTED_ATTRIBUTES`、`EvmSettingParamBuilder` |
