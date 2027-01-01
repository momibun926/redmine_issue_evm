# The last moment of a date, for the records that are counted until a date.
# The date of a record is the one in the time zone of the user, or of the server
# when the user has none (User#time_to_date): the day ends in the same zone.
module EvmDayEnd
  module_function

  # @param [Date] date date
  # @return [Time, ActiveSupport::TimeWithZone] the last moment of the date
  def of(date)
    zone = User.current.time_zone
    start = zone ? zone.local(date.year, date.month, date.day) : date.to_time
    start.end_of_day
  end
end
