# Sends the add-user notices after memberships are saved.
class TeamMembershipAddedMail
  def self.deliver(memberships, actor:)
    new(memberships, actor:).deliver
  end

  def initialize(memberships, actor:)
    @memberships = memberships
    @actor = actor
  end

  def deliver
    return if memberships.blank?

    deliver_to_members
    deliver_to_admins
  end

  private

  attr_reader :memberships, :actor

  def deliver_to_members
    memberships.each do |membership|
      TeamMembershipMailer.member_added(membership, actor:).deliver_now
    end
  end

  def deliver_to_admins
    partner_admins.each { |admin| notice_for(admin).deliver_now }
  end

  def notice_for(admin)
    if memberships.one?
      TeamMembershipMailer.admin_member_added(admin, memberships.first, actor:)
    else
      TeamMembershipMailer.admin_members_added(admin, memberships, actor:)
    end
  end

  def partner_admins
    memberships_on_team = team.team_memberships.includes(:user)
    users = memberships_on_team.where(role_name: 'partner_admin').filter_map(&:user)
    users.uniq - added_users
  end

  def added_users
    memberships.map(&:user)
  end

  def team
    memberships.first.team
  end
end
