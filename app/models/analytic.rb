# The Analtyic represents the user's choices of which report to view
class Analytic
  include ActiveModel::Model

  attr_accessor :date, :config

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
    result = Analytic.new
    result.config = config
    result.date = date_to_use.to_date - count.month
    result
  end

  private

  def add_generic_error
    errors.add(:base, I18n.t('reports.errors.generic'))
  end
end
