require 'rails_helper'

describe Teams::UsersController do
  include Devise::Test::ControllerHelpers

  let(:team_membership) { create(:team_membership, :partner_admin) }
  let(:user) { team_membership.user }
  let(:team) { team_membership.team }
  let(:logger_double) { instance_double(EventLogger) }

  before do
    sign_in user
    allow(logger_double).to receive(:unauthorized_access_attempt)
    allow(logger_double).to receive(:team_membership_created)
    allow(EventLogger).to receive(:new).and_return(logger_double)
  end

  it 'sends the add-user notices after a membership is saved' do
    expect do
      post :create, params: {
        team_id: team.id,
        users: [{ email: 'new.member@gsa.gov', role_name: 'partner_developer' }],
      }
    end.to change { ActionMailer::Base.deliveries.size }.by(2)

    recipients = ActionMailer::Base.deliveries.map { |message| message.to.first }
    expect(recipients).to contain_exactly('new.member@gsa.gov', user.email)
  end

  it 'does not send when the new email is invalid' do
    expect do
      post :create, params: {
        team_id: team.id,
        users: [{ email: 'invalid', role_name: 'partner_developer' }],
      }
    end.to_not change { ActionMailer::Base.deliveries.size }
  end
end
