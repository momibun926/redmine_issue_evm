# Used by the tools that make data (tools/benchmark/ and tools/userope/).
module EvmTools
  # Neither compose nor send the notification mails of Redmine while the block runs. Turning the
  # deliveries off is not enough (a mail is composed all the same, which takes long), so the jobs
  # of the mails are only collected, not performed. The settings of Redmine are not changed.
  def self.without_mails(&)
    adapter = Mailer::DeliveryJob.queue_adapter
    Mailer::DeliveryJob.queue_adapter = :test
    Mailer.with_deliveries(false, &)
  ensure
    Mailer::DeliveryJob.queue_adapter = adapter
  end
end
