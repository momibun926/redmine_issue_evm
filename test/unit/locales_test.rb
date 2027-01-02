require File.expand_path("../test_helper", __dir__)

# The label keys of the plugin that every language file has to hold, so that a page of the plugin
# does not show "translation missing" in any of the languages.
class LocalesTest < ActiveSupport::TestCase
  LOCALE_FILES = Dir[File.expand_path("../../config/locales/*.yml", __dir__)].freeze
  REQUIRED_KEYS = %w[label_baseline label_baseline_none].freeze
  LANGUAGES = LOCALE_FILES.map { |path| File.basename(path, ".yml") }.freeze
  VALIDATED_MODELS = [Evmbaseline, ProjectEvmreport, Evmsetting].freeze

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

  # The messages of the validations begin with the name of the attribute. Without a field_ key in
  # Redmine or in the plugin, that name is the one of the column, in English ("Etc method").
  def test_every_validated_attribute_has_a_name_in_every_language
    attributes = VALIDATED_MODELS.flat_map { |model| validated_attributes(model) }
    # Redmine drops "_id" (project_id is field_project)
    keys = attributes.map { |attribute| :"field_#{attribute.to_s.delete_suffix('_id')}" }.uniq

    LANGUAGES.each do |language|
      missing = keys.reject { |key| I18n.exists?(key, language.to_sym, fallback: false) }
      assert_empty missing, "#{language} lacks names of validated attributes"
    end
  end

  # The text after the name, too: a message that a language lacks is in English, or is
  # "translation missing". The records below are refused by every validation of the models.
  def test_every_validation_message_is_translated
    records = invalid_records
    records.each(&:valid?)
    assert_every_validated_attribute_is_refused(records)

    errors = records.flat_map { |record| record.errors.objects }
    english = messages_of(errors, "en")
    (LANGUAGES - %w[en]).each do |language|
      assert_empty untranslated_messages(errors, english, language), "#{language} lacks messages of validations"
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

  # cspell:ignore Peticiones excluidas Questões excluídas
  # The names of the page of the excluded issues say what it lists, not what to do
  def test_the_page_of_the_excluded_issues_is_not_named_as_an_action
    %i[label_nav_exclude subtitle_evm_exclude_issues].each do |key|
      assert_equal "Peticiones excluidas", I18n.t(key, locale: :es)
      assert_equal "Questões excluídas", I18n.t(key, locale: :pt)
    end
  end

  # cspell:ignore Fecha inicio pasada comenzar Data início passada começadas até relatório
  # "Past start, not started" does not read as started, and PV, EV and AC are up to a date
  def test_the_words_about_dates
    assert_equal "Fecha de inicio pasada, sin comenzar", I18n.t(:label_risk_not_started, locale: :es)
    assert_equal "Data de início passada, não começadas", I18n.t(:label_risk_not_started, locale: :pt)
    %i[explanation_pv explanation_ev explanation_ac].each do |key|
      assert_includes I18n.t(key, locale: :pt), "até uma data de relatório"
    end
  end

  # cspell:ignore Datum reportu estado línea
  def test_the_date_of_a_baseline_is_named_as_a_status_date
    { cs: "Datum reportu baseline", es: "Fecha de estado de la línea base",
      pt: "Data do estado da baseline" }.each do |locale, name|
      assert_equal name, I18n.t(:label_based_on, locale: locale)
      assert_equal name, I18n.t(:field_based_on, locale: locale)
    end
  end

  # cspell:ignore modificados eliminados modificadas removidas Questões
  # The headings of the variance from the baseline name the issues, not what to do
  def test_the_headings_of_the_variance_are_not_named_as_actions
    { en: ["Changed issues", "Removed issues"], es: ["Peticiones modificadas", "Peticiones eliminadas"],
      pt: ["Questões modificadas", "Questões removidas"] }.each do |locale, (changed, removed)|
      assert_equal changed, I18n.t(:subtitle_evm_modify_issues, locale: locale)
      assert_equal removed, I18n.t(:subtitle_evm_remove_issues, locale: locale)
    end
  end

  # The unit of the large values is also the one a new report is saved in
  def test_the_explanation_of_the_unit_names_the_reports
    assert_includes I18n.t(:text_display_unit, locale: :en), "project reports"
    assert_includes I18n.t(:text_display_unit, locale: :ja), "プロジェクト報告"
  end

  private

  def validated_attributes(model)
    attributes = model.validators.flat_map(&:attributes)
    # caution_is_above_late is not a validator of Rails
    attributes += Evmsetting::INDICATORS.map { |indicator| :"caution_#{indicator}" } if model == Evmsetting
    attributes.uniq
  end

  # A new validated attribute has to get an invalid record, or its messages are not checked
  def assert_every_validated_attribute_is_refused(records)
    VALIDATED_MODELS.each do |model|
      refused = records.grep(model).flat_map { |record| record.errors.attribute_names }
      assert_empty validated_attributes(model) - refused, "no invalid #{model} of this test has these attributes"
    end
  end

  # The errors whose message in the language is the English one, or is missing
  def untranslated_messages(errors, english, language)
    errors.zip(english, messages_of(errors, language)).filter_map do |error, en, message|
      "#{error.base.class} #{error.attribute}: #{message}" if message == en || message.match?(/translation missing/i)
    end.uniq
  end

  # The messages without the names of the attributes, as they are at this moment: a message
  # is translated when it is read.
  def messages_of(errors, language)
    I18n.with_locale(language) { errors.map(&:message) }
  end

  def invalid_records
    invalid_baselines + invalid_reports + invalid_settings
  end

  def invalid_baselines
    long_text = "a" * (Evmbaseline::TEXT_MAX_LENGTH + 1)
    [Evmbaseline.new,
     Evmbaseline.new(subject: "a" * (Evmbaseline::SUBJECT_MAX_LENGTH + 1), description: long_text,
                     based_on: Evmbaseline::BASED_ON_RANGE.begin - 1),
     Evmbaseline.new(based_on: Evmbaseline::BASED_ON_RANGE.end + 1)]
  end

  def invalid_reports
    values = ->(value) { ProjectEvmreport::EVM_VALUES.index_with(value) }
    [ProjectEvmreport.new(evm_unit: "x"),
     ProjectEvmreport.new(status_date: Date.new(1999, 12, 31),
                          report_text: "a" * (Evmbaseline::TEXT_MAX_LENGTH + 1),
                          **values.call(ProjectEvmreport::VALUE_LIMIT + 1)),
     ProjectEvmreport.new(values.call(-ProjectEvmreport::VALUE_LIMIT - 1)),
     ProjectEvmreport.new(values.call("a"))]
  end

  def invalid_settings
    # the project of this setting is taken for the next one
    Evmsetting.new(project_id: 1).save!(validate: false)
    ratios = %w[threshold_spi threshold_cpi threshold_cr caution_spi caution_cpi caution_cr]
    hours = %w[threshold_sv threshold_cv caution_sv caution_cv]
    [Evmsetting.new(project_id: 1, etc_method: nil, basis_hours: nil, region: "x", color_scheme: "x",
                    display_unit: "x", **ratios.index_with(0), **hours.index_with(1)),
     Evmsetting.new(etc_method: "x", basis_hours: Evmsetting::MAX_BASIS_HOURS + 1, **ratios.index_with(2),
                    **hours.index_with(Evmsetting::MIN_HOUR_THRESHOLD - 1)),
     Evmsetting.new(basis_hours: "a", **ratios.index_with("a"), **hours.index_with("a")),
     Evmsetting.new(basis_hours: 0),
     # a caution threshold that is not above the late one
     Evmsetting.new(threshold_spi: 0.9, caution_spi: 0.8)]
  end

  def labels_of(language)
    path = File.expand_path("../../config/locales/#{language}.yml", __dir__)
    YAML.safe_load(File.read(path, encoding: "bom|utf-8")).fetch(language)
  end
end
