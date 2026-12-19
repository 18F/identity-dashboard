require 'rails_helper'

RSpec.describe TeamMembershipAddedMail do
  let(:team) { create(:team, name: 'demoTeam') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'new.member@example.gov') }
  let(:membership) { create(:team_membership, :partner_developer, team:, user: member) }

  before { create(:team_membership, :partner_admin, team:, user: actor) }

  it 'sends the member notice and one admin notice when a single user is added' do
    described_class.deliver([membership], actor:)

    recipients = ActionMailer::Base.deliveries.map { |mail| mail.to.first }
    subjects = ActionMailer::Base.deliveries.map(&:subject)
    expect(recipients).to contain_exactly('new.member@example.gov', 'admin@example.gov')
    expect(subjects.join).to include('New team member added to your team')
    expect(subjects.join).to_not include('new team members added')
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
