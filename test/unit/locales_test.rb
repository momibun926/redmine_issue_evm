require File.expand_path("../test_helper", __dir__)

# The label keys of the plugin that every language file has to hold, so that a page of the plugin
# does not show "translation missing" in any of the languages.
class LocalesTest < ActiveSupport::TestCase
  LOCALE_FILES = Dir[File.expand_path("../../config/locales/*.yml", __dir__)].freeze
  REQUIRED_KEYS = %w[label_baseline label_baseline_none].freeze
  LANGUAGES = LOCALE_FILES.map { |path| File.basename(path, ".yml") }.freeze

  def test_the_plugin_has_language_files
    assert_equal %w[cs en es ja pt zh], LOCALE_FILES.map { |path| File.basename(path, ".yml") }.sort
  end

  # The English file is the reference: every other language has all of its keys, and no key of its
  # own, so that a misspelled key does not leave a message untranslated.
  def test_every_language_file_has_the_keys_of_the_english_file
    english = labels_of("en").keys
    (LANGUAGES - %w[en]).each do |language|
      keys = labels_of(language).keys
      assert_empty english - keys, "#{language}.yml lacks keys of en.yml"
      assert_empty keys - english, "#{language}.yml has keys that en.yml does not have"
    end
  end

  def test_every_language_file_has_the_label_keys
    LOCALE_FILES.each do |path|
      language = File.basename(path, ".yml")
      labels = YAML.safe_load(File.read(path, encoding: "bom|utf-8")).fetch(language)
      REQUIRED_KEYS.each do |key|
        assert labels[key].present?, "#{path} has no #{key}"
      end
    end
  end

  # YAML keeps the last of two equal keys without a word, so a new key with the name of an old
  # one would silently change the old message.
  def test_no_language_file_has_a_key_twice
    LOCALE_FILES.each do |path|
      keys = File.readlines(path, encoding: "bom|utf-8").filter_map { |line| line[/\A  ([\w.]+)\s*:/, 1] }
      duplicates = keys.tally.select { |_key, count| count > 1 }.keys
      assert_empty duplicates, "#{File.basename(path)} has keys twice"
    end
  end

  def test_the_count_of_the_issues_has_a_singular
    assert_equal "1 issue", I18n.t(:label_risk_count, locale: :en, count: 1)
    assert_equal "2 issues", I18n.t(:label_risk_count, locale: :en, count: 2)
    assert_equal "1 件", I18n.t(:label_risk_count, locale: :ja, count: 1)
    assert_equal "1 day to the due date", I18n.t(:label_days_to_due, locale: :en, count: 1)
    assert_equal "1 issue, 8 h in total.", I18n.t(:text_parent_hours_alert, locale: :en, count: 1, hours: "8 h")
  end

  # cspell:ignore Problemas excluidos Questões excluídas
  # The names of the page of the excluded issues say what it lists, not what to do
  def test_the_page_of_the_excluded_issues_is_not_named_as_an_action
    %i[label_nav_exclude subtitle_evm_exclude_issues].each do |key|
      assert_equal "Problemas excluidos", I18n.t(key, locale: :es)
      assert_equal "Questões excluídas", I18n.t(key, locale: :pt)
    end
  end

  # The unit of the large values is also the one a new report is saved in
  def test_the_explanation_of_the_unit_names_the_reports
    assert_includes I18n.t(:text_display_unit, locale: :en), "project reports"
    assert_includes I18n.t(:text_display_unit, locale: :ja), "プロジェクト報告"
  end

  private

  def labels_of(language)
    path = File.expand_path("../../config/locales/#{language}.yml", __dir__)
    YAML.safe_load(File.read(path, encoding: "bom|utf-8")).fetch(language)
  end
end
