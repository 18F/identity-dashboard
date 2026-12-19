# Preview the add-user notices at /rails/mailers/team_membership_mailer
class TeamMembershipMailerPreview < ActionMailer::Preview
  def member_added
    TeamMembershipMailer.member_added(sample, actor:)
  end

  def admin_member_added
    TeamMembershipMailer.admin_member_added(actor, sample, actor:)
  end

  def admin_members_added
    TeamMembershipMailer.admin_members_added(actor, samples, actor:)
  end

  def member_removed
    TeamMembershipMailer.member_removed(membership, actor:)
  end

  def admin_member_removed
    TeamMembershipMailer.admin_member_removed(actor, membership, actor:)
  end

  private

  def sample
    samples.first
  end

  def samples
    membership = TeamMembership.where.not(role_name: nil).includes(:user, :team, :role).first
    return built_samples unless membership

    records = membership.team.team_memberships.where.not(role_name: nil)
      .includes(:user, :team, :role).limit(2).to_a
    records.many? ? records : built_samples
  end

  def actor
    User.new(email: 'admin@example.gov')
  end

  def built_samples
    team = Team.new(id: 1, name: 'Example Team')
    [
      built_membership(team, 'new.member@example.gov', 'partner_developer'),
      built_membership(team, 'second.member@example.gov', 'partner_readonly'),
    ]
  end

  def built_membership(team, email, role_name)
    TeamMembership.new(
      user: User.new(email:),
      team:,
      role: Role.new(name: role_name),
      created_at: Time.zone.parse('2026-10-29 19:00:00 UTC'),
    )
  end
end
