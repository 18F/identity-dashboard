# Permission policy for Analytics dashboard
class AnalyticPolicy < BasePolicy
  def index?
    return false unless user

    user.logingov_staff? || user.team_memberships.exists?(
      role_name: ['partner_admin', 'partner_reports_readonly'],
    )
  end

  def fetch?
    index?
  end

  # Weekly data in the CSV export is still being validated, limited to Login.gov admins for now
  def weekly_columns?
    user_has_login_admin_role?
  end

  # Analytic is not currently a db-backed model, so we can skip the Scope child class for now
end
