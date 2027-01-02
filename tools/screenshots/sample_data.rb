# Sample data of the screenshots: the project "E-commerce Site", from 2026-11-30 to 2026-12-30,
# seen on 2026-12-16 (the status date of the screenshots).
User.current = nil
admin = User.find_by!(login: "admin")
admin.update!(password: "admin1234", password_confirmation: "admin1234", must_change_passwd: false, language: "en",
              firstname: "Redmine", lastname: "Admin")
Setting.default_language = "en"
Setting.login_required = "1"
Setting.app_title = "Redmine"

# The user of a login, made when there is none.
def user(login, first, last)
  User.find_by(login: login) || User.create!(login: login, firstname: first, lastname: last, mail: "#{login}@example.com",
                                            password: "password123", password_confirmation: "password123",
                                            language: "en", status: User::STATUS_ACTIVE)
end
alice = user("alice", "Alice", "Brown")
bob = user("bob", "Bob", "Carter")
carol = user("carol", "Carol", "Davis")

project = Project.create!(name: "E-commerce Site", identifier: "ecommerce", is_public: false,
                          description: "Online shop: catalog, cart and payment.",
                          enabled_module_names: %w[issue_tracking time_tracking news documents files wiki calendar gantt Issuevm],
                          tracker_ids: Tracker.pluck(:id))
manager = Role.find_by!(name: "Manager")
developer = Role.find_by!(name: "Developer")
Member.create!(project: project, user: admin, role_ids: [manager.id])
[alice, bob, carol].each { |u| Member.create!(project: project, user: u, role_ids: [developer.id]) }
manager.add_permission!(:view_evms, :manage_evmbaselines, :view_evmbaselines, :manage_evmsettings, :view_project_evmreports,
                        :manage_project_evmreports)
developer.add_permission!(:view_evms, :view_evmbaselines)

r10 = Version.create!(project: project, name: "Release 1.0", effective_date: Date.new(2026, 12, 18))
r11 = Version.create!(project: project, name: "Release 1.1", effective_date: Date.new(2026, 12, 30))
bug, feature, support = %w[Bug Feature Support].map { |name| Tracker.find_by!(name: name) }
closed = IssueStatus.find_by!(name: "Closed")
in_progress = IssueStatus.find_by!(name: "In Progress")
activity = TimeEntryActivity.first

# A date of 2026, the year of the sample data
def d(month, day) = Date.new(2026, month, day)

# An issue with the usual priority and the status "New".
def make_issue(project, subject, tracker, author, attrs = {})
  Issue.create!({ project: project, subject: subject, tracker: tracker, author: author, priority: IssuePriority.default,
                  status: IssueStatus.find_by!(name: "New") }.merge(attrs))
end

# progress on a date: a journal changing the done ratio (and the status), written directly
# (Redmine merges the journals of a user that follow each other)
def progress(issue, ratio, date, user, status: nil)
  issue.reload
  time = Time.utc(date.year, date.month, date.day, 9)
  journal = Journal.new(journalized: issue, user: user, notes: "")
  journal.details << JournalDetail.new(property: "attr", prop_key: "done_ratio", old_value: issue.done_ratio.to_s,
                                       value: ratio.to_s)
  if status
    journal.details << JournalDetail.new(property: "attr", prop_key: "status_id", old_value: issue.status_id.to_s,
                                         value: status.id.to_s)
  end
  journal.save!
  journal.update_columns(created_on: time)
  columns = { done_ratio: ratio, updated_on: time }
  columns[:status_id] = status.id if status
  columns[:closed_on] = time if status&.is_closed?
  Issue.where(id: issue.id).update_all(columns)
end

# spent time of an issue: per_day is a list of [date, hours]
def spend(issue, user, activity, per_day)
  per_day.each do |date, hours|
    TimeEntry.create!(project: issue.project, issue: issue, user: user, author: user, spent_on: date, hours: hours,
                      activity: activity)
  end
end

catalog = make_issue(project, "Product catalog", feature, admin)
cart = make_issue(project, "Shopping cart", feature, admin)
payment = make_issue(project, "Payment", feature, admin)

plan = [
  # key, subject, tracker, assignee, parent, version, start, due, hours
  [:db, "Catalog database design", feature, alice, catalog, r10, d(11, 30), d(12, 2), 16],
  [:list, "Product list page", feature, bob, catalog, r10, d(12, 3), d(12, 8), 24],
  [:search, "Product search", feature, carol, catalog, r10, d(12, 9), d(12, 14), 16],
  [:cart_api, "Cart API", feature, alice, cart, r10, d(12, 3), d(12, 9), 24],
  [:cart_page, "Cart page", feature, bob, cart, r10, d(12, 10), d(12, 16), 24],
  [:rounding, "Cart total is rounded wrongly", bug, carol, cart, r10, d(12, 14), d(12, 15), 4],
  [:gateway, "Payment gateway integration", feature, alice, payment, r10, d(12, 10), d(12, 18), 32],
  [:checkout, "Checkout page", feature, bob, payment, r11, d(12, 17), d(12, 23), 24],
  [:mail, "Order confirmation email", feature, carol, payment, r11, d(12, 21), d(12, 23), 8],
  [:testing, "Release 1.0 testing", support, admin, nil, r10, d(12, 17), d(12, 18), 16],
  [:import, "Product import for administrators", feature, carol, nil, r11, d(12, 24), d(12, 30), 24],
  [:tuning, "Performance tuning", support, alice, nil, r11, d(12, 28), d(12, 30), 12],
  [:login, "Login fails with a long e-mail address", bug, bob, nil, r10, d(12, 1), d(12, 2), 4]
]
issues = plan.to_h do |key, subject, tracker, who, parent, version, start, due, hours|
  [key, make_issue(project, subject, tracker, admin, assigned_to: who, parent_issue_id: parent&.id,
                   fixed_version: version, start_date: start, due_date: due, estimated_hours: hours)]
end
# left out of the calculation: no dates
make_issue(project, "Choose an analytics tool", support, admin, assigned_to: admin)
make_issue(project, "Sort out customer feedback", support, admin)
[catalog, cart, payment].each(&:reload)
# created before the project starts: an issue created after the basis date counts as not started
# in the delays, and the pictures are taken long after that date
Issue.where(project_id: project.id).update_all(created_on: Time.utc(2026, 11, 27, 9))

progress(issues[:login], 100, d(12, 2), bob, status: closed)
progress(issues[:db], 50, d(12, 1), alice, status: in_progress)
progress(issues[:db], 100, d(12, 2), alice, status: closed)
progress(issues[:list], 40, d(12, 7), bob, status: in_progress)
progress(issues[:list], 100, d(12, 9), bob, status: closed)
progress(issues[:cart_api], 50, d(12, 7), alice, status: in_progress)
progress(issues[:cart_api], 100, d(12, 9), alice, status: closed)
progress(issues[:search], 30, d(12, 10), carol, status: in_progress)
progress(issues[:search], 60, d(12, 14), carol)
progress(issues[:search], 100, d(12, 15), carol, status: closed)
progress(issues[:cart_page], 30, d(12, 11), bob, status: in_progress)
progress(issues[:cart_page], 50, d(12, 14), bob)
progress(issues[:cart_page], 70, d(12, 16), bob)
progress(issues[:rounding], 50, d(12, 15), carol, status: in_progress)
progress(issues[:rounding], 75, d(12, 16), carol)
progress(issues[:gateway], 20, d(12, 11), alice, status: in_progress)
progress(issues[:gateway], 40, d(12, 14), alice)
progress(issues[:gateway], 55, d(12, 16), alice)

# the done ratio of the parents, from their children (as Redmine does when a child is saved)
[catalog, cart, payment].each { |parent| issues[:db].send(:recalculate_attributes_for, parent.id) }

workdays = ->(from, to) { (from..to).reject { |day| day.saturday? || day.sunday? } }
spend(issues[:login], bob, activity, [[d(12, 1), 2], [d(12, 2), 1.5]])
spend(issues[:db], alice, activity, workdays.(d(11, 30), d(12, 2)).map { |day| [day, 6] })
spend(issues[:list], bob, activity, workdays.(d(12, 3), d(12, 9)).map { |day| [day, 5] })
spend(issues[:cart_api], alice, activity, workdays.(d(12, 3), d(12, 9)).map { |day| [day, 4.5] })
spend(issues[:search], carol, activity, workdays.(d(12, 9), d(12, 15)).map { |day| [day, 4] })
spend(issues[:cart_page], bob, activity, workdays.(d(12, 10), d(12, 16)).map { |day| [day, 5.5] })
spend(issues[:rounding], carol, activity, [[d(12, 15), 3], [d(12, 16), 2]])
spend(issues[:gateway], alice, activity, workdays.(d(12, 10), d(12, 16)).map { |day| [day, 4] })

Evmsetting.create!(project_id: project.id, user_id: admin.id, view_forecast: true, etc_method: "method2",
                   basis_hours: 8, threshold_spi: 0.9, threshold_cpi: 0.9, threshold_cr: 0.9, region: "us", exclude_holidays: true,
                   color_scheme: "standard", display_unit: "hour",
                   created_on: Time.utc(2026, 11, 27, 9), updated_on: Time.utc(2026, 11, 27, 9))

# baselines: the first plan, and the re-plan after the list page took longer
def baseline(project, subject, description, created, rows)
  b = Evmbaseline.new(project_id: project.id, subject: subject, description: description,
                      author_id: User.find_by!(login: "admin").id, based_on: created.to_date,
                      created_on: created, updated_on: created)
  rows.each do |issue, start, due, hours|
    b.evmbaselineIssues << EvmbaselineIssue.new(issue_id: issue.id, start_date: start, due_date: due,
                                                estimated_hours: hours, leaf: true)
  end
  b.save!
end
row = ->(key, start = nil, due = nil, hours = nil) { i = issues[key]; [i, start || i.start_date, due || i.due_date, hours || i.estimated_hours] }
initial = [row.(:db), row.(:list, nil, d(12, 7), 16), row.(:search), row.(:cart_api), row.(:cart_page),
           row.(:gateway, nil, d(12, 16), 24), row.(:checkout, nil, d(12, 21)), row.(:mail), row.(:testing),
           row.(:import, nil, d(12, 28)), row.(:login)]
replan = [row.(:db), row.(:list), row.(:search), row.(:cart_api), row.(:cart_page),
          row.(:gateway, nil, d(12, 17), 28), row.(:checkout), row.(:mail), row.(:testing),
          row.(:import, nil, d(12, 28)), row.(:login)]
baseline(project, "Initial plan", "The plan agreed at the kick-off.", Time.utc(2026, 11, 27, 9), initial)
baseline(project, "Re-plan (12/07)", "The product list page needs 8h more; the checkout page moves to Release 1.1.",
         Time.utc(2026, 12, 7, 9), replan)

# a report with the values the main page shows on that day, in the unit of the setting
calculator = Object.new.extend(IssueDataFetcher, ProjectEvmBuilder, EvmSettingParamBuilder)
cfg_param = calculator.cfg_param_from_setting(Evmsetting.find_by!(project_id: project.id)).
            merge(basis_date: d(12, 9), baseline_id: Evmbaseline.last.id)
evm = calculator.build_project_evm(project, cfg_param)
report = ProjectEvmreport.new(project_id: project.id, status_date: d(12, 9), baseline_id: Evmbaseline.last.id,
                              report_text: "Catalog and cart API are done. The list page was one day late.",
                              author_id: admin.id, update_user_id: admin.id)
report.assign_evm_hours({ "bac" => evm.bac, "pv" => evm.today_pv, "ev" => evm.today_ev, "ac" => evm.today_ac,
                          "sv" => evm.today_sv, "cv" => evm.today_cv }, cfg_param)
report.save!
puts "project #{project.id}, issues #{Issue.where(project: project).count}, time #{TimeEntry.sum(:hours)}"
