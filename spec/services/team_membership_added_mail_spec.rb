require 'rails_helper'

RSpec.describe TeamMembershipAddedMail do
  let(:team) { create(:team, name: 'Example Team') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'new.member@example.gov') }
  let(:membership) do
    create(:team_membership, :partner_developer, team:, user: member)
  end
  let(:added_at) { Time.zone.parse('2026-10-29 19:00:00 UTC') }

  before do
    create(:team_membership, :partner_admin, team:, user: actor)
    membership.update!(created_at: added_at)
    travel_to(added_at + 3.hours)
  end

  it 'sends the member notice and one admin notice when a single user is added' do
    described_class.deliver([membership], actor:)

    recipients = ActionMailer::Base.deliveries.map { |mail| mail.to.first }
    subjects = ActionMailer::Base.deliveries.map(&:subject)
    expect(recipients).to contain_exactly('new.member@example.gov', 'admin@example.gov')
    expect(subjects.join).to include('New team member added to your team')
    expect(subjects.join).to_not include('new team members added')
  end

  it 'stamps the notice with the membership time and the shared layout' do
    described_class.deliver([membership], actor:)

    body = ActionMailer::Base.deliveries.first.text_part.body.to_s
    expect(body).to include('Example Team')
    expect(body).to include('Sandbox Partner Portal')
    expect(body).to include('3:00 PM (Eastern)')
    expect(body).to_not include('6:00 PM')
  end

  it 'sends one count notice to admins when several users are added' do
    second = create(:team_membership, :partner_readonly, team:, user: create(:user))

    expect do
      described_class.deliver([membership, second], actor:)
    end.to change { ActionMailer::Base.deliveries.size }.by(3)

    admin_mail = ActionMailer::Base.deliveries.find { |mail| mail.to == ['admin@example.gov'] }
    expect(admin_mail.subject).to include('2 new team members added')
  end

  it 'does not email a partner admin who was just added' do
    new_admin = create(:team_membership, :partner_admin, team:)

    described_class.deliver([new_admin], actor:)

    admin_mail = ActionMailer::Base.deliveries.select do |mail|
      mail.subject.include?('added to your team')
    end
    admin_recipients = admin_mail.map { |mail| mail.to.first }
    expect(admin_recipients).to eq(['admin@example.gov'])
    expect(admin_recipients).to_not include(new_admin.user.email)
  end

  it 'sends nothing when no memberships were saved' do
    expect do
      described_class.deliver([], actor:)
    end.to_not change { ActionMailer::Base.deliveries.size }
  end
end
