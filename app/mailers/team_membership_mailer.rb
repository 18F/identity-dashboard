# Renders the team-membership notices from the email designs.
class TeamMembershipMailer < ApplicationMailer
  before_action :assign_portal

  def member_added(membership, actor:)
    assign_added(membership, actor)
    mail(to: membership.user.email, subject: added_subject('member_added'))
  end

  def admin_member_added(admin, membership, actor:)
    assign_added(membership, actor)
    mail(to: admin.email, subject: added_subject('admin_member_added'))
  end

  def admin_members_added(admin, memberships, actor:)
    assign_added_group(memberships, actor)
    mail(to: admin.email, subject: added_subject('admin_members_added', count: @count))
  end

  def member_removed(membership, actor:)
    assign_added(membership, actor)
    mail(to: membership.user.email, subject: added_subject('member_removed'))
  end

  def admin_member_removed(admin, membership, actor:)
    assign_added(membership, actor)
    mail(to: admin.email, subject: added_subject('admin_member_removed'))
  end

  private

  def assign_portal
    @portal_name = if IdentityConfig.store.prod_like_env
                     t('mailer.portal_name_production')
                   else
                     t('mailer.portal_name_sandbox')
                   end
    @portal_label = t('mailer.portal_label', portal_name: @portal_name)
  end

  def assign_added(membership, actor)
    @user = membership.user
    @team = membership.team
    @actor = actor
    @role_name = membership.role.friendly_name
    @added_at = eastern_clock
  end

  def assign_added_group(memberships, actor)
    @actor = actor
    @team = memberships.first.team
    @count = memberships.size
    @added_at = eastern_clock
    @role_groups = memberships.group_by { |membership| membership.role.friendly_name }
  end

  def added_subject(action, **extra)
    t("team_membership_mailer.#{action}.subject", portal_label: @portal_label, **extra)
  end

  def eastern_clock
    time = Time.current.in_time_zone('Eastern Time (US & Canada)')
    "#{time.strftime('%-l:%M %p').strip} (Eastern)"
  end
end
