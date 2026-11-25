# Creates and renders a CSV of Analytics data for an Issuer by Month.
# Passes one or more instances of the Reports to Report::CSV to extract columns.
# Assumes all columns have the same rows.
class AnalyticsReportCsv
  HEADER_ROW = ['', 'Description', 'Requested Month', 'Prior Month', 'Two Months Prior'].freeze
  attr_reader :report_data, :base_report, :first_csv_report

  def initialize(*report_data)
    @report_data = report_data
    @base_report = report_data.first
    @first_csv_report = csv_reports.first
  end

  def report_data_csv
    return headers_only unless report_data.any? && report_data.first.report_information_present?

    full_csv
  end

  def filename
    period_id = base_report.period_calendar_id
    friendly_name = base_report.service_provider_name

    "logingov_#{friendly_name.parameterize.underscore}_#{period_id}.csv"
  end

  private

  def headers_only
    CSV.generate(headers: true) do |csv|
      csv << HEADER_ROW
    end
  end

  def csv_reports
    report_data.map { |r| Report::CSV.new(r) }
  end

  def full_csv
    CSV.generate(headers: true) do |csv|
      add_headers(csv)
      first_csv_report.column.each_key do |key|
        csv << row(key)
      end
    end
  end

  def add_headers(csv)
    csv << HEADER_ROW
    csv << [
      'Start Date',
      I18n.t('reports.descriptions.start_date'),
      *report_data.map(&:formatted_period_start_date),
    ]
  end

  def row(key)
    [
      first_csv_report.column[key][:header],
      first_csv_report.column[key][:description],
      *csv_reports.map { |report| report.data_for(key) },
    ]
  end
end
