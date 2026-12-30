require 'rails_helper'

RSpec.describe TeamMembershipRemovedMail do
  let(:team) { create(:team, name: 'Example Team') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'former.member@example.gov') }
  let(:membership) do
    create(:team_membership, :partner_developer, team:, user: member)
  end
  let(:removed_at) { Time.zone.parse('2026-10-29 19:00:00 UTC') }

  before do
    create(:team_membership, :partner_admin, team:, user: actor)
    membership.update!(created_at: removed_at - 5.hours)
    travel_to(removed_at)
  end

  it 'sends the member notice and one admin notice when a user is removed' do
    described_class.deliver(membership, actor:)

    recipients = ActionMailer::Base.deliveries.map { |mail| mail.to.first }
    subjects = ActionMailer::Base.deliveries.map(&:subject)
    expect(recipients).to contain_exactly('former.member@example.gov', 'admin@example.gov')
    expect(subjects.join).to include('You have been removed from a team')
    expect(subjects.join).to include('Team member removed from your team')
  end

  it 'stamps the notice with the removal time and the shared layout' do
    described_class.deliver(membership, actor:)

    admin_mail = ActionMailer::Base.deliveries.find { |mail| mail.to == ['admin@example.gov'] }
    body = admin_mail.text_part.body.to_s
    expect(body).to include('Example Team')
    expect(body).to include('Sandbox Partner Portal')
    expect(body).to include('3:00 PM (Eastern)')
    expect(body).to_not include('10:00 AM')
  end

  it 'does not email the removed partner admin as an admin' do
    removed_admin = create(:team_membership, :partner_admin, team:)

    described_class.deliver(removed_admin, actor:)

    admin_mail = ActionMailer::Base.deliveries.select do |mail|
      mail.subject.include?('Team member removed')
    end
    admin_recipients = admin_mail.map { |mail| mail.to.first }
    expect(admin_recipients).to eq(['admin@example.gov'])
    expect(admin_recipients).to_not include(removed_admin.user.email)
  end

  it 'sends the member notice when no partner admin remains' do
    team.team_memberships.where(role_name: 'partner_admin').delete_all

    expect do
      described_class.deliver(membership, actor:)
    end.to change { ActionMailer::Base.deliveries.size }.by(1)

    expect(ActionMailer::Base.deliveries.first.to).to eq(['former.member@example.gov'])
  end

  it 'sends nothing when there is no membership' do
    expect do
      described_class.deliver(nil, actor:)
    end.to_not change { ActionMailer::Base.deliveries.size }
  end
end
