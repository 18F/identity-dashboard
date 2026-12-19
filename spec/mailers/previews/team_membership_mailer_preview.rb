# Preview the add-user notices at /rails/mailers/team_membership_mailer
class TeamMembershipMailerPreview < ActionMailer::Preview
  def member_added
    TeamMembershipMailer.member_added(membership, actor:)
  end

  def admin_member_added
    TeamMembershipMailer.admin_member_added(actor, membership, actor:)
  end

  def admin_members_added
    TeamMembershipMailer.admin_members_added(actor, [membership, membership], actor:)
  end

  def member_removed
    TeamMembershipMailer.member_removed(membership, actor:)
  end

  def admin_member_removed
    TeamMembershipMailer.admin_member_removed(actor, membership, actor:)
  end

  private

  def membership
    TeamMembership.where.not(role_name: nil).includes(:user, :team, :role).last || built_membership
  end

  def actor
    User.new(email: 'admin@example.gov')
  end

  def built_membership
    team = Team.new(id: 1, name: 'demoTeam')
    user = User.new(email: 'new.member@example.gov')
    role = Role.new(name: 'partner_developer')
    TeamMembership.new(user:, team:, role:)
  end
end
