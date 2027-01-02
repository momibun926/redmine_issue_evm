require File.expand_path("../functional/evm_functional_test_helper", __dir__)

# The setup of the tests of the attached files: a member who may manage the records, and who
# has no other permission to upload a file.
class EvmAttachmentTestCase < Redmine::IntegrationTest
  include EvmFunctionalTestSupport
  include EvmReportTestSupport

  def setup
    @formatting = Setting.text_formatting
    Setting.text_formatting = "textile"
    set_tmp_attachments_directory
    @project = create_evm_scenario_project
    Role.find(1).add_permission!(*EvmFunctionalTestSupport::PLUGIN_PERMISSIONS)
    Role.find(1).remove_permission!(:add_issues, :edit_issues, :edit_own_issues, :add_issue_notes, :copy_issues,
                                    :manage_files, :manage_news, :add_documents, :edit_documents,
                                    :edit_wiki_pages, :add_messages, :edit_messages, :edit_own_messages)
    create_evm_setting
    log_user("jsmith", "jsmith")
  end

  def teardown
    Setting.text_formatting = @formatting
    super
  end

  private

  # Upload a file, as the script of the form does
  def upload(filename)
    post "/uploads.js?attachment_id=1&filename=#{ERB::Util.url_encode(filename)}",
         params: "image", headers: { "CONTENT_TYPE" => "application/octet-stream" }

    assert_response :success
    Attachment.order(:id).last.token
  end

  def attach(record, filename)
    Attachment.create!(container: record, author: User.find(2),
                       file: mock_file_with_options(original_filename: filename))
  end
end

# The attached files (images) of the baselines and the reports: uploading them, showing them in
# the text, taking them over to the next report and deleting them (EvmAttachable).
class EvmAttachmentsTest < EvmAttachmentTestCase
  def test_a_report_shows_its_uploaded_image_in_the_text
    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-08", report_text: "!chart.png!" },
                   attachments: { "1" => { token: upload("chart.png") } } }

    report = ProjectEvmreport.last
    image = report.attachments.sole
    get "/projects/#{@project.id}/evmreports/#{report.id}"

    assert_response :success
    assert_select ".wiki img[src=?]", "/attachments/download/#{image.id}/chart.png"
    assert_select ".attachments a", text: "chart.png"
  end

  def test_a_baseline_shows_its_uploaded_image_in_the_description
    post "/projects/#{@project.id}/evmbaselines",
         params: { evmbaseline: { subject: "s", based_on: "2026-01-08", description: "!plan.png!" },
                   attachments: { "1" => { token: upload("plan.png") } } }

    baseline = Evmbaseline.last
    image = baseline.attachments.sole
    get "/projects/#{@project.id}/evmbaselines/#{baseline.id}"

    assert_select ".wiki img[src=?]", "/attachments/download/#{image.id}/plan.png"
  end

  def test_updating_adds_files_to_a_baseline_and_to_a_report
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    report = create_report(Date.new(2026, 1, 8), "text")

    patch "/projects/#{@project.id}/evmbaselines/#{baseline.id}",
          params: { evmbaseline: { description: "changed" },
                    attachments: { "1" => { token: upload("a.png") } } }
    patch "/projects/#{@project.id}/evmreports/#{report.id}",
          params: { project_evmreport: { report_text: "changed" },
                    attachments: { "1" => { token: upload("b.png") } } }

    assert_equal ["a.png"], baseline.reload.attachments.map(&:filename)
    assert_equal ["b.png"], report.reload.attachments.map(&:filename)
  end

  def test_a_new_report_takes_over_the_files_that_its_text_uses
    previous = create_report(Date.new(2026, 1, 8), "text")
    attach(previous, "used.png")
    attach(previous, "図 1.png")
    attach(previous, "unused.png")
    attach(previous, "sed.png")

    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-15",
                                        report_text: "!used.png!\n\n!%E5%9B%B3%201.png!" } }

    report = ProjectEvmreport.last
    assert_equal ["used.png", "図 1.png"], report.attachments.map(&:filename).sort
    assert_equal 4, previous.reload.attachments.size
  end

  def test_replacing_a_report_of_the_same_date_keeps_the_files_that_the_new_text_uses
    replaced = create_report(Date.new(2026, 1, 8), "!chart.png!")
    original = attach(replaced, "chart.png")
    attach(replaced, "unused.png")

    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-08", report_text: "!chart.png!" } }

    copy = ProjectEvmreport.where(project_id: @project.id).sole.attachments.sole

    assert_equal "chart.png", copy.filename
    assert_not_equal original.id, copy.id
    assert_path_exists copy.diskfile
  end

  def test_a_name_that_is_a_part_of_a_longer_one_is_not_taken_over
    previous = create_report(Date.new(2026, 1, 8), "text")
    %w[a.png b.png c.png d.png e+f.png].each { |name| attach(previous, name) }

    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-15",
                                        report_text: "a.png.bak b.png-old v1.c.png see d.png. !e+f.png!" } }

    assert_equal ["d.png", "e+f.png"], ProjectEvmreport.last.attachments.map(&:filename).sort
  end

  def test_the_preview_takes_only_a_single_id
    report = create_report(Date.new(2026, 1, 8), "text")
    attach(report, "a.png")
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    attach(baseline, "b.png")

    { "evmreports" => [report, "a.png"], "evmbaselines" => [baseline, "b.png"] }.each do |pages, (record, name)|
      post "/projects/#{@project.id}/#{pages}/preview?id=#{record.id}", params: { text: "!#{name}!" }

      assert_select "img[src*=?]", "/attachments/"
      ["id[]=#{record.id}", "id[x]=#{record.id}"].each do |query|
        post "/projects/#{@project.id}/#{pages}/preview?#{query}", params: { text: "!#{name}!" }

        assert_response :success
        assert_select "img[src*=?]", "/attachments/", 0
      end
    end
  end

  def test_a_new_report_of_a_date_starts_with_the_text_of_the_report_that_it_replaces
    create_report(Date.new(2026, 1, 1), "previous text")
    replaced = create_report(Date.new(2026, 1, 8), "!chart.png!")
    attach(replaced, "chart.png")

    get "/projects/#{@project.id}/evmreports/new?status_date=2026-01-08"

    assert_select "textarea#project_evmreport_report_text", text: /!chart.png!/
    assert_select "p.info", text: I18n.t(:text_report_attachments_carried_over)

    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-08", report_text: "!chart.png!" } }

    report = ProjectEvmreport.where(project_id: @project.id, status_date: Date.new(2026, 1, 8)).sole

    assert_equal ["chart.png"], report.attachments.map(&:filename)
  end

  def test_deleting_a_taken_over_file_keeps_the_file_of_the_previous_report
    previous = create_report(Date.new(2026, 1, 8), "text")
    original = attach(previous, "used.png")
    post "/projects/#{@project.id}/evmreports",
         params: { project_evmreport: { status_date: "2026-01-15", report_text: "!used.png!" } }
    copy = ProjectEvmreport.last.attachments.sole

    delete "/attachments/#{copy.id}"

    assert_not Attachment.exists?(copy.id)
    assert_path_exists original.reload.diskfile
    get "/attachments/download/#{original.id}/used.png"
    assert_response :success
  end

  def test_replacing_the_report_of_a_date_deletes_its_files
    report = create_report(Date.new(2026, 1, 8), "text")
    attach(report, "old.png")

    assert_difference "Attachment.count", -1 do
      post "/projects/#{@project.id}/evmreports",
           params: { project_evmreport: { status_date: "2026-01-08", report_text: "new" } }
    end
  end

  def test_deleting_a_record_or_the_project_deletes_the_files
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    report = create_report(Date.new(2026, 1, 8), "text")
    attach(baseline, "a.png")
    attach(report, "b.png")

    assert_difference "Attachment.count", -2 do
      Project.find(@project.id).destroy
    end
  end
end

# Who can read and delete the attached files, and the pages of Redmine for them.
class EvmAttachmentAccessTest < EvmAttachmentTestCase
  VIEW = %i[view_evmbaselines view_project_evmreports].freeze
  MANAGE = %i[manage_evmbaselines manage_project_evmreports].freeze

  def test_the_files_are_for_those_who_can_see_the_record
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    report = create_report(Date.new(2026, 1, 8), "text")
    files = [attach(baseline, "a.png"), attach(report, "b.png")]
    Role.find(1).remove_permission!(*MANAGE, *VIEW)
    assert_files files, :forbidden, delete: :forbidden

    # viewing: the files can be read, not deleted
    Role.find(1).add_permission!(*VIEW)
    assert_files files, :success, delete: :forbidden

    # managing without viewing: the pages of the records can be seen, so the files too
    Role.find(1).remove_permission!(*VIEW)
    Role.find(1).add_permission!(*MANAGE)
    assert_files files, :success
  end

  def test_the_files_of_a_project_are_not_for_others
    private_project = create_private_project
    report = create_report(Date.new(2026, 1, 8), "text", project_id: private_project.id)
    file = attach(report, "secret.png")

    get "/attachments/download/#{file.id}/secret.png"

    assert_response :forbidden
  end

  def test_a_closed_project_shows_the_files_and_does_not_delete_them
    report = create_report(Date.new(2026, 1, 8), "text")
    file = attach(report, "a.png")
    @project.close

    get "/attachments/download/#{file.id}/a.png"
    assert_response :success
    delete "/attachments/#{file.id}"
    assert_response :forbidden
  end

  # AttachmentsController asks the record, and links to its page
  def test_the_pages_of_redmine_for_the_files_work
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    report = create_report(Date.new(2026, 1, 8), "text")
    { "evmbaselines" => baseline, "project_evmreports" => report }.each do |type, record|
      file = attach(record, "a.png")
      attach(record, "b.png")

      get "/attachments/#{file.id}"
      assert_response :success
      get "/attachments/#{type}/#{record.id}/edit"
      assert_response :success
      get "/attachments/#{type}/#{record.id}/download"
      assert_response :success
      with_settings bulk_download_max_size: 0 do
        get "/attachments/#{type}/#{record.id}/download"
        assert_response :redirect
      end
    end
  end

  private

  def assert_files(files, response, delete: nil)
    files.each do |file|
      get "/attachments/download/#{file.id}/#{file.filename}"
      assert_response response
      next unless delete

      delete "/attachments/#{file.id}"
      assert_response delete
    end
  end
end

# The forms and the preview of the texts with attached files.
class EvmAttachmentFormsTest < EvmAttachmentTestCase
  def test_the_preview_shows_the_saved_images
    report = create_report(Date.new(2026, 1, 8), "text")
    file = attach(report, "a.png")
    src = "/attachments/download/#{file.id}/a.png"

    # editing the report, and writing the next one
    [{ id: report.id }, { status_date: "2026-01-15" }].each do |of|
      post "/projects/#{@project.id}/evmreports/preview?#{of.to_query}", params: { text: "!a.png!" }

      assert_response :success
      assert_select "img[src=?]", src
    end

    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    plan = attach(baseline, "plan.png")
    post "/projects/#{@project.id}/evmbaselines/preview?id=#{baseline.id}", params: { text: "!plan.png!" }

    assert_select "img[src=?]", "/attachments/download/#{plan.id}/plan.png"
  end

  def test_the_preview_does_not_use_the_files_of_another_project
    report = create_report(Date.new(2026, 1, 8), "text", project_id: create_private_project.id)
    file = attach(report, "secret.png")

    post "/projects/#{@project.id}/evmreports/preview?id=#{report.id}", params: { text: "!secret.png!" }

    assert_response :success
    assert_select "img[src=?]", "/attachments/download/#{file.id}/secret.png", 0
  end

  # The fields and the scripts of Redmine to add, paste and drop files
  def test_the_forms_have_the_field_for_files_inside_a_box
    baseline = create_baseline("B", Time.utc(2026, 1, 1), [])
    report = create_report(Date.new(2026, 1, 8), "text")
    attach(report, "a.png")
    ["evmbaselines/new", "evmbaselines/#{baseline.id}/edit", "evmreports/new?status_date=2026-01-15",
     "evmreports/#{report.id}/edit"].each do |path|
      get "/projects/#{@project.id}/#{path}"

      assert_select "form[enctype=?]", "multipart/form-data" do
        assert_select "div.box textarea.wiki-edit"
        assert_select "div.box input[type=file].filedrop"
      end
      assert_select "script[src*=?]", "attachments"
    end
  end
end
