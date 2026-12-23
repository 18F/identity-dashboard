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

  it 'sends notices for saved rows when another email in the batch is invalid' do
    expect do
      post :create, params: {
        team_id: team.id,
        users: [
          { email: 'valid@gsa.gov', role_name: 'partner_developer' },
          { email: 'invalid', role_name: 'partner_developer' },
        ],
      }
    end.to change { ActionMailer::Base.deliveries.size }.by(2)

    expect(response).to render_template(:new)
    recipients = ActionMailer::Base.deliveries.map { |message| message.to.first }
    expect(recipients).to contain_exactly('valid@gsa.gov', user.email)
    expect(team.users.map(&:email)).to include('valid@gsa.gov')
  end

  it 'sends the add-user notices from the wizard create path' do
    expect do
      post :create, params: {
        team_id: team.id,
        wizard: true,
        users: [{ email: 'wizard.member@gsa.gov', role_name: 'partner_developer' }],
      }
    end.to change { ActionMailer::Base.deliveries.size }.by(2)

    recipients = ActionMailer::Base.deliveries.map { |message| message.to.first }
    expect(recipients).to contain_exactly('wizard.member@gsa.gov', user.email)
  end

  it 'does not send while a partner admin still needs confirmation' do
    allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)
    salesforce = instance_double(SalesforceService)
    allow(SalesforceService).to receive(:new).and_return(salesforce)
    allow(salesforce).to receive(:partner_admin_for_team?).and_return(false)

    expect do
      post :create, params: {
        team_id: team.id,
        users: [{ email: 'pending.admin@gsa.gov', role_name: 'partner_admin' }],
      }
    end.to_not change { ActionMailer::Base.deliveries.size }

    expect(response).to render_template(:new)
    expect(team.users.map(&:email)).to_not include('pending.admin@gsa.gov')
  end
end
