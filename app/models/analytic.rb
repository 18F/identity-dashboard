# The Analtyic represents the user's choices of which report to view
class Analytic
  include ActiveModel::Model

  attr_accessor :date, :config
  attr_writer :cadence

  # @return [Symbol] :monthly for a calendar month, :weekly for the week containing #date
  def cadence
    @cadence || :monthly
  end

  def weekly?
    cadence == :weekly
  end

  def uuid
    config&.uuid
  end

  def valid?
    config_valid? && date_valid?
  end

  def config_valid?
    return true if uuid

    add_generic_error
    false
  end

  def date_valid?
    unless /\d{4}-\d{2}-\d{2}/.match?(date.to_s)
      errors.add(:date, :invalid) unless errors.added?(:date, :invalid)
      return false
    end

    begin
      Date.parse date.to_s
    rescue Date::Error
      add_generic_error
      return false
    end

    true
  end

  # @param count [Integer] number of months to count backward
  def months_ago(count)
    date_to_use = date if date_valid?
    date_to_use ||= Reports.available_dates([config]).last
    with_date(date_to_use.to_date - count.month, cadence:)
  end

  # Every week that overlaps the chosen month, oldest first.
  #
  # A week is included when *any* of its days fall inside the month, so the first and last
  # entries routinely start or end outside it. That is intentional: a partner asking for July
  # should see the whole week containing July 1st, not a truncated version of it.
  #
  # @return [Array<Analytic>] one weekly Analytic per week, dated to that week's start (Monday).
  #   Empty when no valid month was chosen.
  def weeks_in_month
    return [] unless date_valid?

    month_start = date.to_date.beginning_of_month
    last_day_of_month = month_start.end_of_month
    week_start = month_start.beginning_of_week

    weeks = []
    while week_start <= last_day_of_month
      weeks << with_date(week_start, cadence: :weekly)
      week_start += 1.week
    end
    weeks
  end

  private

  # @return [Analytic] a copy pointed at a different reporting period. The cadence is required
  #   rather than inherited so that a new caller has to decide what it is asking for.
  def with_date(new_date, cadence:)
    result = Analytic.new
    result.config = config
    result.date = new_date
    result.cadence = cadence
    result
  end

  def add_generic_error
    errors.add(:base, I18n.t('reports.errors.generic'))
  end
end
