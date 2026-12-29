require 'rails_helper'

describe Users::OmniauthController do
  describe '#callback' do
    let(:uuid) { '123-asdf-qwerty' }
    let(:email) { 'test@test.com' }
    let(:omniauth_hash) do
      {
        'info' => {
          'email' => email,
          'all_emails' => [email, 'another@example.com'],
          'uuid' => uuid,
        },
        'credentials' => {
          'id_token' => 'abc123',
        },
      }
    end

    before do
      subject.request.env['omniauth.auth'] = omniauth_hash
    end

    context 'when a user exists and is on a team or allowed to create teams' do
      it 'signs the user in' do
        user = create(:team_member, email:)
        session[:requested_url] = service_providers_url

        expect(subject).to receive(:sign_in).with(user)

        get :callback

        expect(user.reload.uuid).to eq(uuid)
        expect(response).to redirect_to(service_providers_url)
      end
    end

    context 'when a user is not on a team, but is a login.gov admin' do
      it 'signs the user in' do
        user = create(:user, :logingov_admin, email:)
        session[:requested_url] = service_providers_url

        expect(subject).to receive(:sign_in).with(user)

        get :callback

        expect(user.reload.uuid).to eq(uuid)
        expect(response).to redirect_to(service_providers_url)
      end
    end

    context 'when a user exists but is on no team and not allowed to create teams' do
      it 'redirects to the empty user path' do
        create(:user, email:)
        session[:requested_url] = service_providers_url

        expect(subject).to_not receive(:sign_in)

        get :callback

        expect(response).to redirect_to(users_none_url)
      end
    end

    context 'when a user does not exist' do
      let(:email) { 'test@test.agency․gov' }

      it 'redirects to the empty user path' do
        expect(subject).to_not receive(:sign_in)

        get :callback

        expect(response).to redirect_to(users_none_url)
      end
    end

    context 'when a user signs in twice' do
      it 'does not redirect again to the first requested url' do
        user = create(:team_member, email:)
        session[:requested_url] = service_providers_url

        get :callback

        expect(subject).to receive(:sign_in).with(user)

        get :callback

        expect(user.reload.uuid).to eq(uuid)
        expect(response).to redirect_to(root_path)
      end
    end

    context 'in a prod_like_env' do
      before do
        allow(IdentityConfig.store).to receive_messages(prod_like_env: true)
        subject.request.env['omniauth.auth'] = omniauth_hash
      end

      context 'when a user does not exist' do
        let(:email) { 'test@test.agency․gov' }

        it 'redirects to the empty user path' do
          expect(subject).to_not receive(:sign_in)

          get :callback

          expect(response).to redirect_to(users_none_url)
        end
      end

      context 'when a user exists and is on a team or allowed to create teams' do
        it 'signs the user in' do
          user = create(:team_member, email:)
          session[:requested_url] = service_providers_url

          expect(subject).to receive(:sign_in).with(user)

          get :callback

          expect(user.reload.uuid).to eq(uuid)
          expect(response).to redirect_to(service_providers_url)
        end
      end
    end
  end

  describe '#failure' do
    it 'redirects to the landing page when the user cancels at the IdP' do
      get :failure, params: {
        message: 'callback_access_denied',
        origin: 'http://test.host/system-use?',
        strategy: 'logindotgov',
      }

      expect(response).to redirect_to(root_path)
    end

    it 'renders the IdP 503 page for other failures' do
      get :failure, params: {
        message: 'openid_discovery',
        origin: 'http://test.host/system-use?',
        strategy: 'logindotgov',
      }

      expect(response).to have_http_status(:service_unavailable)
      expect(response.redirect?).to be_falsey
      expect(response.body).to include('Login.gov is unavailable. (503)')
    end
  end

  describe '#callback (allowed tld)' do
    let(:uuid) { '123-asdf-qwerty' }
    let(:email) { 'test@gsa.gov' }
    let(:omniauth_hash) do
      {
        'info' => {
          'email' => email,
          'all_emails' => [email, 'another@example.com'],
          'uuid' => uuid,
        },
        'credentials' => {
          'id_token' => 'abc123',
        },
      }
    end

    before do
      subject.request.env['omniauth.auth'] = omniauth_hash
    end

    context 'when a user exists but is on no team' do
      it 'signs the user in' do
        user = create(:user, email:)
        session[:requested_url] = service_providers_url

        expect(subject).to receive(:sign_in).with(user)

        get :callback

        expect(user.reload.uuid).to eq(uuid)
        expect(response).to redirect_to(service_providers_url)
      end
    end
  end
end
