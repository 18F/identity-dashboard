require 'rails_helper'

describe Teams::UsersController do
  include Devise::Test::ControllerHelpers

  let(:team_membership) { create(:team_membership, :partner_admin) }
  let(:user) { team_membership.user }
  let(:team) { team_membership.team }
  let(:removed_membership) { create(:team_membership, :partner_developer, team:) }
  let(:logger_double) { instance_double(EventLogger) }

  before do
    sign_in user
    allow(logger_double).to receive(:unauthorized_access_attempt)
    allow(logger_double).to receive(:team_membership_destroyed)
    allow(EventLogger).to receive(:new).and_return(logger_double)
  end

  it 'sends the remove-user notices after the membership is deleted' do
    removed_email = removed_membership.user.email

    expect do
      post :destroy, params: { team_id: team.id, id: removed_membership.user.id }
    end.to change { ActionMailer::Base.deliveries.size }.by(2)

    expect(team.users.reload.map(&:email)).to_not include(removed_email)
    recipients = ActionMailer::Base.deliveries.map { |message| message.to.first }
    expect(recipients).to contain_exactly(removed_email, user.email)
  end

  it 'does not send when the current user cannot remove the membership' do
    developer = create(:team_membership, :partner_developer, team:)
    sign_in developer.user

    expect do
      post :destroy, params: { team_id: team.id, id: removed_membership.user.id }
    end.to_not change { ActionMailer::Base.deliveries.size }

    expect(response).to be_unauthorized
    expect(team.users.reload).to include(removed_membership.user)
  end

  it 'does not send when a partner admin tries to remove themselves' do
    expect do
      post :destroy, params: { team_id: team.id, id: user.id }
    end.to_not change { ActionMailer::Base.deliveries.size }

    expect(response).to be_unauthorized
    expect(team.users.reload).to include(user)
  end

  it 'sends when a login.gov admin removes themselves from the team' do
    staff = create(:user)
    TeamMembership.find_or_build_logingov_admin(staff).save!
    staff_membership = create(:team_membership, :partner_developer, team:, user: staff)
    sign_in staff

    expect do
      post :destroy, params: { team_id: team.id, id: staff.id }
    end.to change { ActionMailer::Base.deliveries.size }.by(2)

    expect(team.users.reload).to_not include(staff)
    recipients = ActionMailer::Base.deliveries.map { |message| message.to.first }
    expect(recipients).to contain_exactly(staff.email, user.email)
    expect(TeamMembership.find_by(id: staff_membership.id)).to be_nil
  end
end
