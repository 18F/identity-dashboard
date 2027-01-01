require 'rails_helper'

describe Teams::UsersController do
  include Devise::Test::ControllerHelpers
  let(:user) { team_membership.user }
  let(:team) { team_membership.team }
  let(:user_to_delete) { create(:team_membership, team:).user }
  let(:valid_email) { 'user1@gsa.gov' }
  let(:invalid_email) { 'invalid' }
  let(:logger_double) { instance_double(EventLogger) }

  shared_examples_for 'can create valid users' do
    it 'saves valid info' do
      post :create, params: {
        team_id: team.id,
        users: [{ email: valid_email, role_name: 'partner_developer' }],
      }

      expect(response).to redirect_to(team_users_path(team))
      saved_user_emails = team.reload.users.map(&:email)
      expect(saved_user_emails).to include(valid_email)
    end

    it 'does not save invalid info' do
      post :create, params: {
        team_id: team.id,
        users: [{ email: invalid_email, role_name: 'partner_developer' }],
      }

      saved_user_emails = team.reload.users.map(&:email)
      expect(saved_user_emails).to_not include(invalid_email)
    end
  end

  shared_examples_for 'destroys user' do
    it 'removes the user' do
      expect(team.users).to include(user_to_delete)
      expect do
        post :destroy, params: { team_id: team.id, id: user_to_delete.id }
      end.to change { TeamMembership.count }.by(-1)
      expect(team.users).to_not include(user_to_delete)
    end
  end

  shared_examples_for 'cannot destroy user' do
    it 'is not allowed' do
      expect(team.users).to include(user_to_delete)
      expect do
        post :destroy, params: { team_id: team.id, id: user_to_delete.id }
      end.to_not(change { TeamMembership.count })
      expect(team.users.reload).to include(user_to_delete)
      expect(response).to be_unauthorized
    end
  end

  context 'when logged in' do
    before do
      sign_in user
      allow(logger_double).to receive(:unauthorized_access_attempt)
      allow(EventLogger).to receive(:new).and_return(logger_double)
    end

    context 'with Partner Admin role' do
      let(:team_membership) { create(:team_membership, :partner_admin) }

      describe '#index' do
        it 'returns OK with the expected template' do
          get :index, params: { team_id: team.id }
          expect(response).to be_ok
          expect(response).to render_template(:index)
        end

        context 'when accessed by team uuid' do
          let(:team_with_uuid) { create(:team, uuid: SecureRandom.uuid) }
          let!(:team_membership_with_uuid) do
            create(:team_membership, :partner_admin, team: team_with_uuid, user: user)
          end

          it 'finds the team by uuid' do
            get :index, params: { team_id: team_with_uuid.uuid }
            expect(response).to be_ok
            expect(assigns(:team_memberships).map(&:team).uniq).to eq([team_with_uuid])
          end
        end
      end

      describe '#new' do
        it 'returns OK with the expected template' do
          get :new, params: { team_id: team.id }
          expect(response).to be_ok
          expect(response).to render_template(:new)
        end

        it 'assigns roles_for_options as a helper' do
          get :new, params: { team_id: team.id }
          # roles_for_options is already a helper_method, just verify it's accessible
          expect(controller.roles_for_options).to be_an(Array)
          expect(controller.roles_for_options.first).to be_an(Array)
        end
      end

      describe '#create' do
        before { allow(logger_double).to receive(:team_membership_created) }
        it_behaves_like 'can create valid users'

        context 'logging' do
          it 'calls log.team_membership_created before save' do
            post :create, params: {
              team_id: team.id,
              users: [{ email: valid_email, role_name: 'partner_developer' }],
            }
            membership = TeamMembership.find_by(user: User.find_by(email: valid_email), team:)
            # Logging happens before save, so id is nil and attributes are in pending changes format
            changes = {
              'id' => nil,
              'user_id' => { 'new' => membership.user_id, 'old' => nil },
              'group_id' => { 'new' => membership.group_id, 'old' => nil },
              'role_name' => { 'new' => membership.role_name, 'old' => nil },
              'team_user' => membership.user.email,
              'team' => membership.team.name,
            }

            expect(logger_double).to have_received(:team_membership_created).with(
              changes: hash_including(changes),
            )
          end
        end

        context 'with batch user params' do
          let(:valid_emails) { ['user1@gsa.gov', 'user2@gsa.gov'] }

          it 'creates multiple users at once' do
            post :create, params: {
              team_id: team.id,
              users: valid_emails.map { |email| { email: email, role_name: 'partner_developer' } },
            }

            expect(response).to redirect_to(team_users_path(team))
            saved_emails = team.reload.users.map(&:email)
            valid_emails.each { |email| expect(saved_emails).to include(email) }
          end

          it 'assigns the specified role to each user' do
            post :create, params: {
              team_id: team.id,
              users: [
                { email: 'dev@gsa.gov', role_name: 'partner_developer' },
                { email: 'readonly@gsa.gov', role_name: 'partner_readonly' },
              ],
            }

            dev_membership = TeamMembership.find_by(user: User.find_by(email: 'dev@gsa.gov'),
                                                    team: team)
            readonly_membership = TeamMembership.find_by(
              user: User.find_by(email: 'readonly@gsa.gov'), team: team,
            )
            expect(dev_membership.role_name).to eq('partner_developer')
            expect(readonly_membership.role_name).to eq('partner_readonly')
          end

          it 'uses set_default_role when no role is specified' do
            post :create, params: {
              team_id: team.id,
              users: [{ email: 'norole@gsa.gov', role_name: '' }],
            }

            membership = TeamMembership.find_by(user: User.find_by(email: 'norole@gsa.gov'),
                                                team: team)
            expect(membership).to be_present
          end

          it 're-renders new with errors when an email is invalid' do
            post :create, params: {
              team_id: team.id,
              users: [
                { email: 'valid@gsa.gov', role_name: 'partner_developer' },
                { email: 'invalid', role_name: 'partner_developer' },
              ],
            }

            expect(response).to render_template(:new)
          end

          it 're-renders new with errors when an email is blank' do
            post :create, params: {
              team_id: team.id,
              users: [{ email: '', role_name: 'partner_developer' }],
            }

            expect(response).to render_template(:new)
            expect(assigns(:errors)).to be_present
          end

          it 'shows already a member error for duplicate team member' do
            existing_user = create(:team_membership, team: team).user

            post :create, params: {
              team_id: team.id,
              users: [{ email: existing_user.email, role_name: 'partner_developer' }],
            }

            expect(response).to render_template(:new)
            error_messages = assigns(:errors).flat_map { |e| e[:messages] }
            expect(error_messages.join).to include('is already a member of the team')
          end

          context 'when saving raises ActiveRecord::RecordInvalid' do
            it 'shows a friendly message for a duplicate user_id error' do
              existing_user = create(:team_membership, team:).user
              invalid_membership = TeamMembership.new(user: existing_user, team:)
              invalid_membership.errors.add(:user_id, :taken)
              allow_any_instance_of(TeamMembership).to receive(:save)
                .and_raise(ActiveRecord::RecordInvalid.new(invalid_membership))

              post :create, params: {
                team_id: team.id,
                users: [{ email: existing_user.email, role_name: 'partner_developer' }],
              }

              expect(response).to redirect_to(new_team_user_path)
              expect(flash[:error]).to include("<strong>#{existing_user.email}</strong>")
            end

            it 'shows the full validation message for any other error' do
              invalid_membership = TeamMembership.new
              invalid_membership.errors.add(:role_name, :invalid, message: 'is not valid')
              allow_any_instance_of(TeamMembership).to receive(:save)
                .and_raise(ActiveRecord::RecordInvalid.new(invalid_membership))

              post :create, params: {
                team_id: team.id,
                users: [{ email: 'someone@gsa.gov', role_name: 'partner_developer' }],
              }

              expect(response).to redirect_to(new_team_user_path)
              expect(flash[:error]).to include('Role name is not valid')
            end
          end

          it 'does not add a member with a role it cannot give' do
            post :create, params: {
              team_id: team.id,
              users: [{ email: 'staff@gsa.gov', role_name: 'logingov_admin' }],
            }

            expect(response).to be_unauthorized
            expect(team.reload.users.map(&:email)).to_not include('staff@gsa.gov')
          end

          context 'in prod_like_env' do
            before { allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true) }

            it 'does not add a partner admin even when confirmed' do
              post :create, params: {
                team_id: team.id,
                confirm_partner_admin: true,
                users: [{ email: 'admin@gsa.gov', role_name: 'partner_admin' }],
              }

              expect(response).to be_unauthorized
              expect(team.reload.users.map(&:email)).to_not include('admin@gsa.gov')
            end
          end

          context 'when one entry needs partner admin confirmation' do
            before do
              # Only Login.gov admins are offered the partner admin role in prod_like_env
              TeamMembership.find_or_build_logingov_admin(user).save!
              allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)
              create(:service_provider, team:)
              salesforce_double = instance_double(SalesforceService)
              allow(SalesforceService).to receive(:new).and_return(salesforce_double)
              allow(salesforce_double).to receive(:partner_admin_for_team?).and_return(false)
            end

            it 'does not save any users until confirmed' do
              post :create, params: {
                team_id: team.id,
                users: [
                  { email: 'dev@gsa.gov', role_name: 'partner_developer' },
                  { email: 'admin@gsa.gov', role_name: 'partner_admin' },
                ],
              }

              expect(response).to render_template(:new)
              expect(team.reload.users.map(&:email)).to_not include('dev@gsa.gov', 'admin@gsa.gov')
              expect(assigns(:needs_confirmation).map(&:to_h)).to eq(
                [{ 'email' => 'admin@gsa.gov', 'role_name' => 'partner_admin' }],
              )
            end

            it 'saves both users once confirmed' do
              post :create, params: {
                team_id: team.id,
                confirm_partner_admin: true,
                users: [
                  { email: 'dev@gsa.gov', role_name: 'partner_developer' },
                  { email: 'admin@gsa.gov', role_name: 'partner_admin' },
                ],
              }

              expect(response).to redirect_to(team_users_path(team))
              saved_emails = team.reload.users.map(&:email)
              expect(saved_emails).to include('dev@gsa.gov', 'admin@gsa.gov')
            end
          end

          context 'when a verified partner admin is added to a team without service providers' do
            before do
              # Only Login.gov admins are offered the partner admin role in prod_like_env
              TeamMembership.find_or_build_logingov_admin(user).save!
              allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)
              salesforce_double = instance_double(SalesforceService)
              allow(SalesforceService).to receive(:new).and_return(salesforce_double)
              allow(salesforce_double).to receive(:partner_admin_for_team?).and_return(true)
            end

            it 'saves the user without confirmation' do
              post :create, params: {
                team_id: team.id,
                users: [{ email: 'admin@gsa.gov', role_name: 'partner_admin' }],
              }

              expect(response).to redirect_to(team_users_path(team))
              expect(team.reload.users.map(&:email)).to include('admin@gsa.gov')
            end
          end
        end
      end

      describe '#update' do
        let(:updatable_team_membership) { create(:team_membership, :partner_developer, team:) }

        before { allow(logger_double).to receive(:team_membership_updated) }

        it 'allows valid roles' do
          put :update, params: {
            team_id: team.id,
            id: updatable_team_membership.user.id,
            team_membership: { role_name: 'partner_readonly' },
          }
          updatable_team_membership.reload
          expect(updatable_team_membership.role.name).to eq('partner_readonly')
        end

        it 'does not accept invalid roles' do
          put :update, params: {
            team_id: team.id,
            id: updatable_team_membership.user.id,
            team_membership: { role_name: 'totally-fake-role' },
          }
          expect(response).to be_unauthorized
          updatable_team_membership.reload
          expect(updatable_team_membership.role.friendly_name).to eq('Sandbox Team Dev')

          expect(logger_double).to_not have_received(:team_membership_updated)
        end

        it 'is unauthorized if the policy role list is empty' do
          policy_double = TeamMembershipPolicy.new(user, updatable_team_membership)
          expect(policy_double).to receive(:roles_for_edit).and_return([]).at_least(:once)
          allow(TeamMembershipPolicy).to receive(:new).and_return(policy_double)
          put :update, params: {
            team_id: team.id,
            id: updatable_team_membership.user.id,
            team_membership: { role_name: Role.last.name },
          }
          expect(response).to be_unauthorized
          expect(logger_double).to_not have_received(:team_membership_updated)
        end

        context 'logging' do
          let(:updatable_team_membership) { create(:team_membership, :partner_readonly, team:) }

          it 'logs updates to team member roles' do
            put :update, params: {
              team_id: team.id,
              id: updatable_team_membership.user.id,
              team_membership: { role_name: 'partner_developer' },
            }

            changes = {
              'role_name' => { 'old' => 'partner_readonly', 'new' => 'partner_developer' },
              'id' => updatable_team_membership.id,
              'team_user' => updatable_team_membership.user.email,
              'team' => updatable_team_membership.team.name,
            }

            expect(logger_double).to have_received(:team_membership_updated).with(
              changes:,
            )
          end

          it 'does not log updates when roles are unchanged' do
            put :update, params: {
              team_id: team.id,
              id: updatable_team_membership.user.id,
              team_membership: { role_name: 'partner_readonly' },
            }

            expect(logger_double).to_not have_received(:team_membership_updated)
          end
        end
      end

      describe '#show' do
        it 'renders an 404 error' do
          get :show, params: { team_id: team.id, id: '1337' }
          expect(response).to have_http_status(:not_found)
        end
      end

      describe '#remove_confirm' do
        it 'is allowed for others' do
          get :remove_confirm, params: { team_id: team.id, id: user_to_delete.id }
          expect(response).to be_ok
          expect(response).to render_template(:remove_confirm)
        end

        it 'is not allowed for self' do
          get :remove_confirm, params: { team_id: team.id, id: user.id }
          # If unauthorized, the option to delete should not show up in the UI
          # so it is acceptable to show "unauthorized" instead of a redirect
          expect(response).to be_unauthorized
          expect(response).to_not render_template(:remove_confirm)
          expect(logger_double).to have_received(:unauthorized_access_attempt)
        end
      end

      describe '#destroy' do
        before { allow(logger_double).to receive(:team_membership_destroyed) }
        it_behaves_like 'destroys user'

        context 'when a user attempts to destroy themselves' do
          let(:user_to_delete) { user }

          it_behaves_like 'cannot destroy user'

          it 'does not log an event' do
            post :destroy, params: { team_id: team.id, id: user_to_delete.id }
            expect(logger_double).to_not have_received(:team_membership_destroyed)
          end
        end

        context 'logging' do
          it 'calls log.team_membership_destroyed' do
            team_membership = TeamMembership.find_by(user: user_to_delete, team:)
            post :destroy, params: { team_id: team.id, id: user_to_delete.id }

            changes = team_membership.attributes.except('created_at', 'updated_at').merge(
              'team_user' => user_to_delete.email,
              'team' => team_membership.team.name,
            )

            expect(logger_double).to have_received(:team_membership_destroyed).with(
              changes: hash_including(changes),
            )
          end
        end
      end
    end

    context 'with partner_developer role' do
      let(:team_membership) { create(:team_membership, :partner_developer) }

      describe '#index' do
        it 'returns OK with the expected template' do
          get :index, params: { team_id: team.id }
          expect(response).to be_ok
          expect(response).to render_template(:index)
        end
      end

      describe '#new' do
        it 'is not allowed' do
          get :new, params: { team_id: team.id }
          expect(response).to be_unauthorized
          expect(logger_double).to have_received(:unauthorized_access_attempt)
        end
      end

      describe '#create' do
        it 'is not allowed' do
          post :create, params: {
            team_id: team.id,
            users: [{ email: valid_email, role_name: 'partner_developer' }],
          }
          expect(response).to be_unauthorized
          expect(logger_double).to have_received(:unauthorized_access_attempt)
        end
      end

      describe '#remove_confirm' do
        it 'is not allowed' do
          get :remove_confirm, params: { team_id: team.id, id: user_to_delete.id }
          expect(response).to be_unauthorized
          expect(logger_double).to have_received(:unauthorized_access_attempt)
        end
      end

      describe '#destroy' do
        it_behaves_like 'cannot destroy user'
      end
    end

    context 'with Partner Readonly role' do
      let(:team_membership) { create(:team_membership, :partner_readonly) }
      let(:user_to_change) { create(:team_membership, team:).user }

      describe '#index' do
        it 'is not allowed' do
          get :index, params: { team_id: team.id }
          expect(response).to be_unauthorized
        end
      end

      describe '#new' do
        it 'is not allowed' do
          get :new, params: { team_id: team.id }
          expect(response).to be_unauthorized
        end
      end

      describe '#edit' do
        it 'is not allowed' do
          get :edit, params: { team_id: team.id, id: user_to_change.id }
          expect(response).to be_unauthorized
        end
      end

      describe '#create' do
        it 'is not allowed' do
          post :create, params: {
            team_id: team.id,
            users: [{ email: build(:user).email, role_name: 'partner_developer' }],
          }
          expect(response).to be_unauthorized
        end
      end

      describe '#update' do
        it 'is not allowed' do
          post :update, params: {
            team_id: team.id,
            id: user_to_change.id,
            team_membership: { role_name: 'partner_readonly' },
          }
          expect(response).to be_unauthorized
        end
      end

      describe '#remove_confirm' do
        it 'is not allowed' do
          get :remove_confirm, params: { team_id: team.id, id: user_to_delete.id }
          expect(response).to be_unauthorized
        end
      end

      describe '#destroy' do
        it_behaves_like 'cannot destroy user'
      end
    end

    context 'as login.gov admin' do
      let(:team_membership) { create(:team_membership) }

      before do
        user.save!
        TeamMembership.find_or_build_logingov_admin(user).save!
      end

      describe '#new' do
        context 'in prod_like_env' do
          before { allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true) }

          it 'offers partner_admin as a role option' do
            get :new, params: { team_id: team.id }
            role_names = controller.roles_for_options.map(&:last)
            expect(role_names).to include('partner_admin')
          end
        end
      end

      describe '#create' do
        before { allow(logger_double).to receive(:team_membership_created) }

        it 'adds themself to a partner team with a chosen role' do
          other_team = create(:team)
          post :create, params: {
            team_id: other_team.id,
            users: [{ email: user.email, role_name: 'partner_admin' }],
          }

          expect(response).to redirect_to(team_users_path(other_team))
          expect(other_team.reload.users).to include(user)
        end
      end

      describe '#remove_confirm' do
        it 'is allowed for others' do
          get :remove_confirm, params: { team_id: team.id, id: user_to_delete.id }
          expect(response).to be_ok
          expect(response).to render_template(:remove_confirm)
        end

        # TeamMembership in this team does not determin login.gov admin rights
        # so a login.gov admin is safe to remove themself from this team.
        it 'is allowed for self' do
          get :remove_confirm, params: { team_id: team.id, id: user.id }
          expect(response).to be_ok
          expect(response).to render_template(:remove_confirm)
        end
      end

      describe '#destroy' do
        before { allow(logger_double).to receive(:team_membership_destroyed) }
        it_behaves_like 'destroys user'

        context 'for self' do
          let(:user_to_delete) { user }

          # TeamMembership in this team does not determine login.gov admin rights
          # so a login.gov admin is safe to remove themself from this team.
          it_behaves_like 'destroys user'
        end
      end
    end
  end
end
