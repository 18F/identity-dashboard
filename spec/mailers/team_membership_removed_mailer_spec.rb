require 'rails_helper'

RSpec.describe TeamMembershipMailer, 'when a user is removed' do
  let(:team) { create(:team, name: 'demoTeam') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'former.member@example.gov') }
  let(:membership) do
    create(:team_membership, :partner_developer, team:, user: member)
  end
  let(:sent_at) { Time.zone.parse('2026-10-29 19:00:00 UTC') }

  before { travel_to(sent_at) }

  describe '#member_removed' do
    let(:mail) { described_class.member_removed(membership, actor:) }

    it 'tells the removed member which portal removed them' do
      expect(mail.to).to eq(['former.member@example.gov'])
      expect(mail.subject).to include('You have been removed from a team')
      expect(mail.subject).to include('Sandbox Partner Portal')
      expect(mail.text_part.body.to_s).to include('contact your team admin')
    end
  end

  describe '#admin_member_removed' do
    let(:mail) { described_class.admin_member_removed(actor, membership, actor:) }

    it 'tells the partner admin who lost access' do
      body = mail.text_part.body.to_s

      expect(mail.to).to eq(['admin@example.gov'])
      expect(mail.subject).to include('Team member removed from your team')
      expect(body).to include('no longer have access')
      expect(body).to include('former.member@example.gov removed by admin@example.gov')
      expect(body).to include('3:00 PM (Eastern)')
      expect(body).to include('Removed from demoTeam')
      expect(body).to include('Sandbox Team Dev access revoked')
    end
  end
end
