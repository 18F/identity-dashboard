class AnalyticsController < ApplicationController # :nodoc:
  DEFAULT_GRAPH_OPTIONS = { download: true }.freeze

  before_action -> { authorize analytic }
  before_action :validate_and_compile_errors
  after_action :verify_authorized
  after_action :verify_policy_scoped

  # /reports
  def index
    respond_to do |format|
      format.html do
        populate_data_for_html
        flash[:error] = I18n.t('reports.errors.no_team') if @application_count.zero?
      end
      format.csv do
        report = AnalyticsReportCsv.new(*three_months_of_reports, weekly: weekly_reports)

        track_report_exported
        send_data report.report_data_csv, filename: report.filename
      end
    end
  end

  def fetch
    # TODO: This needs to change to disable or remove the View report button
    return redirect_to analytics_path unless analytic.config

    track_report_viewed

    redirect_to analytics_path(team: analytic.config.team,
                               uuid: analytic.config.uuid,
                               date: analytic.date) and return
  end

  private

  def track_report_viewed
    log.report_viewed(
      service_provider_issuer: analytic.config.issuer,
      team_id: analytic.config.team.id,
      date: analytic.date,
    )
  end

  def track_report_exported
    log.report_exported(
      service_provider_issuer: analytic.config.issuer,
      team_id: analytic.config.team.id,
      date: analytic.date,
    )
  end

  def populate_data_for_html
    @teams = available_service_providers.map(&:team).uniq
    @team = analytic_params[:team].presence
    @dates = available_report_dates
    @graphs_ready = analytic_params.present? && @analytic.errors.empty?
    @application_count = available_service_providers.count
  end

  def validate_and_compile_errors
    return if analytic_params.blank? || (analytic.valid? && reports.valid?)

    @error = [analytic.errors.full_messages + reports.errors.full_messages].join(' ')
  end

  def analytic_params
    return params.permit(:team, :uuid, :date, :format) unless params[:analytic]

    params.require(:analytic).permit(:team, :uuid, :date)
  end

  def analytic
    return @analytic if @analytic

    @analytic = Analytic.new
    return @analytic unless current_user

    sp = service_provider
    @analytic.config = sp
    @analytic.date = (analytic_params[:date].presence || available_report_dates.first if sp)

    @analytic
  end

  def service_provider
    available_service_providers.find_by(
      uuid: analytic_params[:uuid],
    )
  end

  def permitted_teams
    teams = current_user.report_scoped_teams.includes([:service_providers]).filter do |team|
      team.service_providers.present?
    end
    return teams if current_user.logingov_staff?

    current_user.team_memberships.where(
      role: ['partner_admin', 'partner_reports_readonly'],
      team: [teams],
    ).map(&:team)
  end

  def available_service_providers
    @available_service_providers ||= policy_scope(ServiceProvider).where(
      issuer: AnalyticsReportStorage.new.all_issuers,
    ).where(team: permitted_teams)
  end

  def available_report_dates
    @available_report_dates ||= begin
      dates = Reports.available_dates(available_service_providers)
      dates.values.flatten.uniq.sort.reverse.presence || fallback_report_dates
    end
  end

  def fallback_report_dates
    Reports.monthly_dates_since(Reports::EARLIEST_REPORT_DATE)
  end

  def reports
    @reports ||= Reports.new(analytic)
  end

  def three_months_of_reports
    @three_months_of_reports ||= [
      reports,
      Reports.new(analytic.months_ago(1)),
      Reports.new(analytic.months_ago(2)),
    ]
  end

  # One report per week overlapping the requested month, but only for issuers that publish
  # weekly reports at all. Most do not yet, and for those this costs a single cached folder
  # lookup and no per-week work. Only built for CSV exports, never for the HTML page.
  def weekly_reports
    @weekly_reports ||= if weekly_reports_available?
                          analytic.weeks_in_month.map do |week|
                            Reports.new(week, cadence: :weekly)
                          end
                        else
                          []
                        end
  end

  # Weekly data is still being validated, so it is limited to Login.gov Admins for now
  def weekly_reports_available?
    policy(analytic).weekly_columns? &&
      analytic.config.present? &&
      AnalyticsReportStorage.weekly_reports?(analytic.config.issuer)
  end
end
