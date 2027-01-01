require 'rails_helper'

RSpec.describe TeamMembershipMailer do
  let(:team) { create(:team, name: 'Example Team') }
  let(:actor) { create(:user, email: 'admin@example.gov') }
  let(:member) { create(:user, email: 'new.member@example.gov') }
  let(:membership) do
    create(:team_membership, :partner_developer, team:, user: member)
  end
  let(:sent_at) { Time.zone.parse('2026-10-29 19:00:00 UTC') }

  before { travel_to(sent_at) }

  describe '#member_added' do
    let(:mail) { described_class.member_added(membership, actor:) }

    it 'addresses the new member and names the team, role, and actor' do
      expect(mail.to).to eq(['new.member@example.gov'])
      expect(mail.subject).to include('Sandbox Partner Portal')
      expect(mail.subject).to include('You have been added to a team')
      expect(mail.text_part.body.to_s).to include('Example Team')
      expect(mail.text_part.body.to_s).to include('Sandbox Team Dev')
      expect(mail.text_part.body.to_s).to include('admin@example.gov')
      expect(mail.text_part.body.to_s).to include('3:00 PM (Eastern)')
      expect(mail.html_part.body.to_s).to include('contact your team admin')
    end

    it 'keeps the summary lead gray and the detail rows white' do
      html = mail.html_part.body.to_s

      expect(html).to include('summary-lead')
      expect(html).to include('bgcolor="#f0f0f0"')
      expect(html).to include('bgcolor="#ffffff"')
    end

    it 'stamps the summary with the membership time' do
      membership.update!(created_at: sent_at)
      travel_to(sent_at + 3.hours)

      body = described_class.member_added(membership, actor:).text_part.body.to_s

      expect(body).to include('3:00 PM (Eastern)')
      expect(body).to_not include('6:00 PM')
    end
  end

  describe '#admin_member_added' do
    let(:mail) { described_class.admin_member_added(actor, membership, actor:) }

    it 'addresses the partner admin about the one new member' do
      expect(mail.to).to eq(['admin@example.gov'])
      expect(mail.subject).to include('New team member added to your team')
      expect(mail.html_part.body.to_s).to include('manage your team')
      expect(mail.text_part.body.to_s).to include('new.member@example.gov')
      expect(mail.text_part.body.to_s).to include('Assigned Sandbox Team Dev access')
    end

    it 'writes the apostrophe in the plain text version as text' do
      body = mail.text_part.body.to_s

      expect(body).to include("If this was a mistake, manage your team's users in the")
      expect(body).to_not include('&#39;')
    end
  end

  describe '#admin_members_added' do
    let(:second_member) { create(:user, email: 'second.member@example.gov') }
    let(:second_membership) do
      create(:team_membership, :partner_readonly, team:, user: second_member)
    end
    let(:mail) do
      described_class.admin_members_added(actor, [membership, second_membership], actor:)
    end

    it 'addresses the partner admin with the count and each role group' do
      expect(mail.subject).to include('2 new team members added to your team')
      body = mail.text_part.body.to_s
      expect(body).to include('Added as Sandbox Team Dev')
      expect(body).to include('new.member@example.gov')
      expect(body).to include('Added as Team Readonly')
      expect(body).to include('second.member@example.gov')
    end

    it 'writes the apostrophe in the plain text version as text' do
      body = mail.text_part.body.to_s

      expect(body).to include("If this was a mistake, manage your team's users in the")
      expect(body).to_not include('&#39;')
    end
  end

  context 'when prod_like_env is true' do
    let(:mail) { described_class.member_added(membership, actor:) }

    before do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)
    end

    it 'uses the production portal name and production role label' do
      expect(mail.subject).to include('Production Partner Portal')
      expect(mail.text_part.body.to_s).to include('Production Team Dev')
    end
  end
end
