# This class ingests report data from the data warehouse and breaks down the metadata such as
# date range and service provider details.
#
# It then passes off to child classes any calculating or derived statistics, handling of mapping
# field names to friendly names, and other concerns about prepping the data to be ready to display.
class Reports
  # This is here to enable errors
  include ActiveModel::Model

  EARLIEST_REPORT_DATE = Date.new(2025, 10, 1).freeze

  attr_reader :issuer, :chosen_date

  # @param configs [Array] of ServiceProvider records
  # @return [Hash<String, Array<String>>] issuer => monthly report date strings
  #   (newest first), computed from each service provider's first full month
  #   on the prod portal
  def self.available_dates(configs)
    configs.index_by(&:issuer).transform_values do |sp|
      monthly_dates_since(start_date_for(sp))
    end
  end

  def self.list_all_reports(user)
    issuers = user.report_scoped_sps.map(&:issuer)
    AnalyticsReportStorage.list_by_issuer(issuers)
  end

  # @return [Array<String>] monthly date strings (newest first) from the most
  #   recently available month back through start_date. The current month is
  #   never included since it hasn't completed yet and so has no report data.
  #   Last month is only included on or after the configured report_turnover_day.
  def self.monthly_dates_since(start_date)
    current = Date.current.beginning_of_month.prev_month
    current = current.prev_month if Date.current.day < IdentityConfig.store.report_turnover_day
    dates = []
    while current >= start_date
      dates << current.strftime('%F')
      current = current.prev_month
    end
    dates
  end

  # @return [Date] the first full month a service provider has data for,
  #   floored at EARLIEST_REPORT_DATE. When reports aren't backed by S3, the
  #   service provider's creation date is ignored so all dates back to
  #   EARLIEST_REPORT_DATE are available.
  def self.start_date_for(service_provider)
    return EARLIEST_REPORT_DATE unless AnalyticsReportStorage.use_s3?

    [
      service_provider.created_at.to_date.beginning_of_month + 1.month,
      EARLIEST_REPORT_DATE,
    ].max
  end
  private_class_method :start_date_for

  # @param analytic [Analytic] the user's chosen service provider and reporting period
  # @param cadence [Symbol] :monthly for a calendar month, :weekly for the week containing
  #   the analytic's date. Weekly reports are only published for some issuers, so a weekly
  #   instance may legitimately have no data.
  def initialize(analytic, cadence: :monthly)
    @cadence = cadence
    @issuer = analytic.config&.issuer
    @chosen_date = analytic.date.to_datetime if analytic.date_valid?
    @chosen_date ||= DateTime.now
    @storage = AnalyticsReportStorage.new(issuer, period_start_as_string)
    @raw_data = unwrap(weekly? ? @storage.fetch_week : @storage.fetch)
  end

  def weekly?
    @cadence == :weekly
  end

  def time_interval_size
    weekly? ? 'week' : 'month'
  end

  def data
    return {} unless has_raw_data?

    @data ||= @raw_data['data'] || {}
  end

  def data_valid?
    return true if data.keys.any?

    errors.add(:base, I18n.t('reports.errors.no_data'))
    false
  end

  def fraud
    @fraud ||= Report::Fraud.new(self)
  end

  def usage
    @usage ||= Report::Usage.new(self)
  end

  def authentication
    @authentication ||= Report::Authentication.new(self)
  end

  def idv
    @idv ||= Report::IdV.new(self)
  end

  # Public so the view can check if report data was found
  # and display "Data not available for this month" when it wasn't
  def has_raw_data?
    @raw_data.present? && @raw_data.any?
  end

  def service_provider_name
    provider_information['service_provider_name'].to_s
  end

  # rubocop:disable Rails/Delegate
  def report_information_present?
    report_information.present?
  end
  # rubocop:enable Rails/Delegate

  def formatted_period_start_date
    return '' if report_information.blank?

    Date.parse(report_information['period_start_date']).strftime('%Y-%m-%d')
  end

  def period_calendar_id
    report_information['period_calendar_id']
  end

  private

  def provider_information
    return {} unless has_raw_data?

    @provider_information || @raw_data['provider_information']
  end

  def report_information
    return {} unless has_raw_data?

    @report_information || @raw_data['report_information']
  end

  # Weekly reports are keyed by the Monday that starts the week; monthly reports by the 1st.
  def period_start_as_string
    period_start = weekly? ? chosen_date.beginning_of_week : chosen_date.beginning_of_month
    period_start.strftime('%F')
  end

  # Unwrap nested arrays from report JSON:
  # [[{hash}]] or [{hash}] -> {hash}
  def unwrap(data)
    data = data[0] while data.is_a?(Array)
    data || {}
  end
end
