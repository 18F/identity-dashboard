# Creates and renders a CSV of Analytics data for an Issuer by Month.
# Passes one or more instances of the Reports to Report::CSV to extract columns.
# Assumes all columns have the same rows.
class AnalyticsReportCsv
  MONTH_HEADERS = ['Requested Month', 'Prior Month', 'Two Months Prior'].freeze
  HEADER_ROW = ['', 'Category', 'Description', *MONTH_HEADERS].freeze

  attr_reader :report_data, :weekly_report_data, :initial_report_data, :template_csv

  # @param report_data [Array<Reports>] monthly reports, most recent first
  # @param weekly [Array<Reports>] every week overlapping the requested month, oldest first.
  #   Each week carries its full seven days of data even when only one of those days falls
  #   inside the requested month.
  def initialize(*report_data, weekly: [])
    @report_data = report_data
    @weekly_report_data = weekly
    @initial_report_data = report_data.first
    @template_csv = csv_reports.first
  end

  def report_data_csv
    return headers_only unless report_data.any? && report_data.first.report_information_present?

    full_csv
  end

  def filename
    period_id = initial_report_data.period_calendar_id
    friendly_name = initial_report_data.service_provider_name

    "logingov_#{friendly_name.parameterize.underscore}_#{period_id}.csv"
  end

  private

  # Weekly reports are only published for some issuers. Emitting a run of empty "Week N"
  # columns for everyone else would be noise, so the weekly columns appear only when at
  # least one week actually has data. Once any week has data, every overlapping week gets a
  # column so that "Week 3" always means the third week overlapping the month.
  def weekly_columns?
    return @weekly_columns if defined?(@weekly_columns)

    @weekly_columns = weekly_report_data.any?(&:report_information_present?)
  end

  def header_row
    return HEADER_ROW unless weekly_columns?

    [*HEADER_ROW, *weekly_report_data.each_index.map { |index| "Week #{index + 1}" }]
  end

  def headers_only
    CSV.generate(headers: true) do |csv|
      csv << header_row
    end
  end

  def csv_reports
    @csv_reports ||= report_data.map { |r| Report::CSV.new(r) }
  end

  def weekly_csv_reports
    @weekly_csv_reports ||= weekly_report_data.map { |r| Report::CSV.new(r) }
  end

  def full_csv
    CSV.generate(headers: true) do |csv|
      add_headers(csv)
      template_csv.column.each_key do |key|
        csv << row(key)
      end
    end
  end

  def add_headers(csv)
    csv << header_row
    csv << [
      'Start Date', '',
      I18n.t('reports.descriptions.start_date'),
      *month_cells(report_data.map(&:formatted_period_start_date)),
      *week_cells(weekly_report_data.map(&:formatted_period_start_date))
    ]
  end

  def row(key)
    [
      *default_csv_columns(key),
      *month_cells(csv_reports.map { |report| report.data_for(key) }),
      *weekly_csv_reports.map { |report| report.data_for(key) },
    ]
  end

  def default_csv_columns(key)
    [
      template_csv.column[key][:header],
      template_csv.column[key][:category],
      template_csv.column[key][:description],
      *month_cells(csv_reports.map { |report| report.data_for(key) }),
      *week_cells(weekly_csv_reports.map { |report| report.data_for(key) }),
    ]
  end

  # Fewer than three months may be passed in. That is harmless while the month columns are
  # last, but once weekly columns follow them the short row would slide Week 1 underneath the
  # "Prior Month" header, so pad out to the full set of month columns first.
  def month_cells(cells)
    return cells unless weekly_columns?

    padding = [MONTH_HEADERS.length - cells.length, 0].max
    [*cells, *Array.new(padding, '')]
  end

  def week_cells(cells)
    weekly_columns? ? cells : []
  end
end
