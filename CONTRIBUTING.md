# Contributing to redmine_issue_evm

Thank you for your interest in the EVM plugin. Bug reports, ideas, translations and pull requests
are all welcome.

[日本語](CONTRIBUTING_ja.md)

* [Reporting a bug or asking for a feature](#reporting-a-bug-or-asking-for-a-feature)
* [Branches](#branches)
* [Pull requests](#pull-requests)
* [Tests](#tests)
* [Coding style](#coding-style)
* [Translations](#translations)
* [Database migrations](#database-migrations)
* [Code reference (YARD)](#code-reference-yard)
* [License](#license)

## Reporting a bug or asking for a feature

* First look at the [FAQ and troubleshooting](docs/en/faq.md): many questions about the values
  (BAC, PV, EV, parent issues, working days) are answered there.
* Open an issue with the **Bug report** or **Feature request** form. For a bug, give the versions of
  Redmine, Ruby and the plugin, and the steps to see it.
* You may write in English or in Japanese.
* **Do not report a security problem in a public issue.** See [SECURITY.md](SECURITY.md).

## Branches

| Branch | What it is |
| --- | --- |
| `master` | The released versions. |
| `redmine7` | Development for Redmine 7. **Send your pull requests to this branch.** |

## Pull requests

1. Fork the repository and make a branch from `redmine7`.
2. Make one change per pull request, and keep it small enough to review.
3. Add or change tests for what you changed (see [Tests](#tests)).
4. Run RuboCop and the tests on your machine (see below). GitHub Actions runs them again on the
   pull request: RuboCop, the autoload check (`bin/rails zeitwerk:check`) and all the tests, on
   Redmine 7.0.4 and Ruby 4.0, once with PostgreSQL and once with MySQL (the tests in 4 processes), and the browser check below (`.github/workflows/tests.yml`). Once a
   week they also run against the development version of Redmine; to do that by hand, use "Run
   workflow" on the "Actions" tab with `master` as the Redmine version.
5. Open the pull request against `redmine7` and fill in the template.

Please **do not**:

* edit `CHANGELOG.md` / `CHANGELOG_ja.md`: the maintainer writes them at the release, from the
  pull requests;
* change the version in `init.rb`.

Commit messages are in English. The first line says what the change does
(for example, "List the issues of the rows of SV and CV on pages of their own"); the body says why,
and what a user will see.

## Tests

The step-by-step guide (preparing the test database, the helpers, how to write a test) is
[docs/dev/testing.md](docs/dev/testing.md). How the code is built, and the tables of the plugin, are
in [docs/dev/architecture.md](docs/dev/architecture.md).

The tests are in `test/`: `unit` (models, calculation, helpers), `functional` (controllers and
pages) and `integration` (navigation between pages and the REST API). They run in the test
environment of Redmine, with Redmine's test database.

Run all of them from the Redmine folder, the same way as GitHub Actions:

```bash
bundle exec ruby -Itest -e 'Dir["plugins/redmine_issue_evm/test/**/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
```

or one file:

```bash
bundle exec ruby -Itest plugins/redmine_issue_evm/test/unit/locales_test.rb
```

## Coding style

* **Browser check** (needs Google Chrome): opens the main pages in headless Chrome and checks that
  there is no JavaScript error and that the charts are drawn. It is not part of "all the tests";
  run it after a change of the views, the JavaScript or the style sheets.

  ```bash
  bin/rails test plugins/redmine_issue_evm/test/system/evm_pages_check.rb
  ```

* **RuboCop**: the settings are in `.rubocop.yml` (with rubocop-rails and rubocop-performance).
  Run it in the plugin folder with Redmine's Gemfile, as GitHub Actions does:

  ```bash
  cd plugins/redmine_issue_evm
  BUNDLE_GEMFILE=../../Gemfile bundle exec rubocop --ignore-parent-exclusion
  ```

  Always give `--ignore-parent-exclusion`: Redmine's `.rubocop.yml` excludes `plugins/`, so
  without it no file is inspected (`0 files inspected`).

  If a cop has to be turned off for a line, use `# rubocop:disable` on that line only and say why.
* **Autoloading**: Redmine loads the plugin with Zeitwerk, so the file name must match the class or
  module name (`lib/evm_hidden_risks.rb` defines `EvmHiddenRisks`). Check it with
  `bin/rails zeitwerk:check` in the Redmine folder.
* **Comments**: write the comments of classes and methods in English, with YARD tags
  (`@param`, `@return`). See [Code reference (YARD)](#code-reference-yard).
* **Text on the pages**: do not write text in the views or the controllers; add a key to the
  language files (see [Translations](#translations)).
* **Line endings**: text files have LF line endings, also on Windows (`.gitattributes`).
* **Markdown**: GitHub Actions checks every `.md` file with markdownlint (Node.js 22 or later). The
  rules, and why some are switched off, are in `.markdownlint.jsonc`.

  ```bash
  npx markdownlint-cli2@0.25.0 "**/*.md" "#.github/pull_request_template.md"
  ```

* **Spell check** (optional, not run by GitHub Actions): the settings and the list of accepted words
  are in `cspell.config.yaml`.

  ```bash
  npx cspell --no-progress "**/*.{rb,erb,rsb,js,css,yml,yaml,md,rake,sh,py}"
  ```

  Add a word to `words` in `cspell.config.yaml` when it is right (a name in the code, for example).

## Translations

The plugin supports English, Japanese, Chinese, Czech, Spanish and Portuguese. The language files are
in `config/locales/` (`en.yml`, `ja.yml`, `zh.yml`, `cs.yml`, `es.yml`, `pt.yml`).

* **`en.yml` is the reference.** When you add a key, add it to **every** language file. If you cannot
  translate it, put the English text in the other files; a translator can fix it later.
* Name keys with the prefixes already used: `label_` (labels and headings), `field_`
  (form fields), `text_` (sentences), `explanation_` (the explanations of the EVM values),
  `indicator_`, `subtitle_`, `permission_` and so on.
* `test/unit/locales_test.rb` checks that every file has exactly the keys of `en.yml` and no key
  twice. Run it after editing the files.
* **To correct or improve a translation**, editing one language file is enough.
* **To add a language**, add a file with all the keys of `en.yml`, add the language to the list in
  `test_the_plugin_has_language_files` of `locales_test.rb`, and add it to "Languages and
  translators" in `README.md` and `README_ja.md`.

The documents are in English and Japanese: `README.md` / `README_ja.md`, `docs/en/` / `docs/ja/`,
`CHANGELOG.md` / `CHANGELOG_ja.md`. When you change one of them, change the other one too (or say in
the pull request that it is not done, and the maintainer will do it).

## Database migrations

The tables of the plugin are made by the migrations in `db/migrate/`
(`evmsettings`, `evmbaselines`, `evmbaseline_issues` and `project_evmreports`).

* Number a new migration after the last one (`016_...`).
* Write `up` and `down`, so that `bundle exec rake redmine:plugins:migrate NAME=redmine_issue_evm VERSION=0`
  can remove the plugin. Guard the changes as the existing migrations do
  (`column_exists?`, `if_not_exists: true`).
* Say in the pull request that a migration is needed: every user has to run
  `bundle exec rake redmine:plugins:migrate` when updating.

## Code reference (YARD)

The classes and methods have YARD comments, so you can read them as HTML on your machine.
The generated files are not committed (`doc/` and `.yardoc/` are in `.gitignore`).

```text
gem install yard
cd plugins/redmine_issue_evm
yard doc                  # writes doc/index.html
yard server --reload      # or browse it at http://localhost:8808
yard stats --list-undoc   # lists what has no comment
```

## License

The plugin is under the GNU General Public License v2 ([LICENSE](LICENSE)). By sending a pull
request, you agree that your contribution is under the same license.
