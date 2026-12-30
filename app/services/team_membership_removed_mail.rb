# Sends the remove-user notices after a membership is deleted.
class TeamMembershipRemovedMail
  def self.deliver(membership, actor:)
    new(membership, actor:).deliver
  end

  def initialize(membership, actor:)
    @membership = membership
    @actor = actor
  end

  def deliver
    return if membership.blank?

    TeamMembershipMailer.member_removed(membership, actor:).deliver_now
    partner_admins.each do |admin|
      TeamMembershipMailer.admin_member_removed(admin, membership, actor:).deliver_now
    end
  end

  private

  attr_reader :membership, :actor

  def partner_admins
    membership.team.team_memberships
      .where(role_name: 'partner_admin')
      .where.not(user_id: membership.user_id)
      .includes(:user)
      .filter_map(&:user)
  end
end
