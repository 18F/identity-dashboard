require 'rails_helper'

RSpec.describe TeamMembershipMailer, 'when a user is removed' do
  let(:team) { create(:team, name: 'Example Team') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'former.member@example.gov') }
  let(:membership) do
    create(:team_membership, :partner_developer, team:, user: member)
  end
  let(:removed_at) { Time.zone.parse('2026-10-29 19:00:00 UTC') }

  before do
    membership.update!(created_at: removed_at - 5.hours)
    travel_to(removed_at)
  end

  describe '#member_removed' do
    let(:mail) { described_class.member_removed(membership, actor:) }

    it 'tells the removed member which portal removed them' do
      expect(mail.to).to eq(['former.member@example.gov'])
      expect(mail.subject).to include('You have been removed from a team')
      expect(mail.subject).to include('Sandbox Partner Portal')
      expect(mail.text_part.body.to_s).to include('contact your team admin')
      expect(mail.html_part.body.to_s).to include('You have been removed from a team')
    end
  end

  describe '#admin_member_removed' do
    let(:mail) { described_class.admin_member_removed(actor, membership, actor:) }

    it 'tells the partner admin who lost access' do
      body = mail.text_part.body.to_s
      html = mail.html_part.body.to_s

      expect(mail.to).to eq(['admin@example.gov'])
      expect(mail.subject).to include('Team member removed from your team')
      expect(body).to include('no longer have access')
      expect(body).to include('former.member@example.gov removed by admin@example.gov')
      expect(body).to include('3:00 PM (Eastern)')
      expect(body).to_not include('10:00 AM')
      expect(body).to include('Removed from Example Team')
      expect(body).to include('Sandbox Team Dev access revoked')
      expect(body).to include('in the Login.gov Sandbox Partner Portal.')
      expect(body).to_not include('in the .')
      expect(html).to include('summary-lead')
      expect(html).to include('bgcolor="#f0f0f0"')
      expect(html).to include('in the Login.gov Sandbox Partner Portal.')
    end
  end

  context 'when prod_like_env is true' do
    let(:mail) { described_class.admin_member_removed(actor, membership, actor:) }

    before do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)
    end

    it 'uses the production portal name and production role label' do
      expect(mail.subject).to include('Production Partner Portal')
      expect(mail.text_part.body.to_s).to include('Production Team Dev')
      expect(mail.text_part.body.to_s).to include('in the Login.gov Production Partner Portal.')
    end
  end
end
