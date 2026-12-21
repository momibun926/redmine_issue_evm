# セキュリティポリシー

[English](SECURITY.md)

## サポートするバージョン

セキュリティの修正は、プラグインの最新のリリースにだけ行います。

| バージョン | Redmine | サポート |
| --- | --- | --- |
| 7.0.x（最新） | 7.0 以上 | あり |
| それより前 | | なし |

## 脆弱性の報告

**脆弱性は、公開の Issue に書かないでください。**

GitHub の [非公開の脆弱性報告（Private vulnerability reporting）](https://github.com/momibun926/redmine_issue_evm/security/advisories/new) で報告してください（リポジトリの **Security** タブ → **Report a vulnerability**）。

次のことを書いてください。

* プラグイン、Redmine、Ruby のバージョン
* 攻撃者に何ができるか、そのために必要な権限（例: 「EVMプラグインタブの表示」の権限を持たないメンバー）
* 再現の手順

プラグインは作者が1人で空き時間に保守しているので、回答までの期間は決めていません。できるだけ早く回答し、問題が解決したら、CHANGELOG に記載して修正版をリリースします。
