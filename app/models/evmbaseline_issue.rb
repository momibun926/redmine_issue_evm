# baseline issue model: the plan of an issue when the baseline was saved
# (issue_id, start_date, due_date, estimated_hours ...). It stays when the
# issue is deleted.
class EvmbaselineIssue < ApplicationRecord
  # Relations
  belongs_to :evmbaseline
end
