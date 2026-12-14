require 'rails_helper'
require 'time'

RSpec.describe EventLogger do
  subject(:log) do
    EventLogger.new(
      user:,
      request:,
      session:,
      logger:,
    )
  end

  let(:visit_id) { 'test_token' }
  let(:event_name) { 'Trackable Event' }
  let(:path) { 'fake_path' }
  let(:uuid) { 'a2c4d6e8-1234-abcd-ab12-aa11bb22cc33' }
  let(:user) { create(:user, uuid:) }
  let(:session) { { visit_token: visit_id } }
  let(:logger) { object_double(Rails.logger) }
  let(:request) { FakeRequest.new }
  let(:request_attributes) do
    {
      visit_id:,
      user_id: uuid,
      user_role: user&.primary_role&.name,
      user_ip: FakeRequest.new.remote_ip,
      hostname: FakeRequest.new.host,
      user_agent: FakeRequest.new.user_agent,
      browser_name: 'Unknown Browser',
      browser_version: '0.0',
      browser_platform_name: 'Unknown',
      browser_platform_version: '0',
      browser_device_name: 'Unknown',
      browser_mobile: false,
      browser_bot: false,
    }
  end
  let(:sp) { create(:service_provider) }

  describe '.new' do
    context 'with an unreachable log file' do
      before do
        expect(IdentityConfig.store).to receive(:event_log_filename)
          .and_return('/root/failure/.inaccessible/event.log')
      end

      it 'falls back to Rails.logger when being run in Kubernetes as a review-app' do
        initial_pg_host = ENV['POSTGRES_HOST']
        ENV['POSTGRES_HOST'] = 'test-db.review-apps.identitysandbox.gov'
        allow(Rails.logger).to receive(:info)

        subject = EventLogger.new
        test_event = "test_event_#{rand(1..1000)}"
        subject.track_event(test_event)

        expect(Rails.logger).to have_received(:info).with(match(%("name":"#{test_event}")))
        ENV['POSTGRES_HOST'] = initial_pg_host
      end

      it 'throws an error when not a Kubernetes review-app' do
        expect { EventLogger.new }.to raise_error(Errno::ENOENT)
      end
    end
  end

  describe '#track_event' do
    it 'collects data and sends the event to the backend' do
      expect(logger).to receive(:info).with(match(event_name))

      log.track_event('Trackable Event')
    end

    it 'does not track nil values' do
      expect(logger).to_not receive(:info).with(match('\"example\":nil'))

      log.track_event('Trackable Event', { example: nil })
    end
  end

  describe '#track_event with session_started_at' do
    let(:session_start_time) { Time.zone.parse('2026-01-07 10:00:00') }
    let(:session) { { visit_token: visit_id, session_started_at: session_start_time } }

    it 'includes session_started_at in the logged data' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj['session_started_at']).to eq(session_start_time.as_json)
      end

      log.track_event('test_event')
    end

    context 'when session_started_at is nil' do
      let(:session) { { visit_token: visit_id } }

      it 'does not include session_started_at in the logged data' do
        expect(logger).to receive(:info) do |data|
          obj = JSON.parse(data)
          expect(obj).to_not have_key('session_started_at')
        end

        log.track_event('test_event')
      end
    end
  end

  describe '#session_duration' do
    let(:name) { 'partner_portal_session_duration' }
    let(:session_started_at) { Time.zone.parse('2026-01-07 10:00:00') }
    let(:session_ended_at) { Time.zone.parse('2026-01-07 10:45:00') }
    let(:expected_duration_seconds) { 2700 } # 45 minutes

    it 'logs partner_portal_session_duration event with correct properties' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        event_props = obj['properties']['event_properties']
        expect(obj['name']).to eq(name)
        expect(event_props['session_started_at']).to eq(session_started_at.as_json)
        expect(event_props['session_ended_at']).to eq(session_ended_at.as_json)
        expect(event_props['session_duration_seconds']).to eq(expected_duration_seconds)
      end

      log.session_duration(
        session_started_at: session_started_at,
        session_ended_at: session_ended_at,
      )
    end
  end

  describe '#redirect' do
    let(:name) { 'partner_portal_redirect' }

    let(:event_properties) do
      {
        'origin_url' => 'https://old.url',
        'destination_url' => 'https://new.url',
      }
    end

    it 'logs partner_portal_redirect event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties:, name:)
          .deep_stringify_keys)
      end

      log.redirect(event_properties)
    end
  end

  describe '#visit_token' do
    it 'returns the session visit_token' do
      expect(log.visit_token).to eq('test_token')
    end

    context 'when the session visit token is not set' do
      let(:log) do
        EventLogger.new(
          user:,
          request:,
          session: nil,
          logger:,
        )
      end

      before do
        allow(SecureRandom).to receive(:uuid).and_return('abcdef123456')
      end

      it 'generates a new visit token' do
        expect(log.visit_token).to eq('abcdef123456')
        expect(SecureRandom).to have_received(:uuid)
      end

      it 'only calls SecureRandom.uuid once' do
        2.times { log.visit_token }

        expect(SecureRandom).to have_received(:uuid).once
      end
    end
  end

  describe '#extraction_request' do
    let(:name) { 'partner_portal_extract_test_action' }
    let(:event_properties) { { param1: 'value1' } }

    it 'logs extract action events' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties:, name:)
          .deep_stringify_keys)
      end

      log.extraction_request('test_action', event_properties)
    end
  end

  describe '#wizard_step_updated' do
    let(:name) { 'partner_portal_wizard_step_updated' }
    let(:step_name) { 'first_step' }

    it 'logs partner_portal_wizard_step_updated event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { step_name: }, name:)
          .deep_stringify_keys)
      end

      log.wizard_step_updated(step_name:)
    end
  end

  describe '#sp_created' do
    let(:name) { 'partner_portal_sp_created' }
    let(:changes) do
      {
        id: sp.id,
        friendly_name: sp.friendly_name,
        team: sp.team&.name,
        created_at: sp.created_at.as_json,
        updated_at: sp.updated_at.as_json,
      }
    end

    it 'logs partner_portal_sp_created event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.sp_created(changes:)
    end
  end

  describe '#sp_updated' do
    let(:name) { 'partner_portal_sp_updated' }
    let(:changes) do
      {
        id: sp.id,
        friendly_name: sp.friendly_name,
        team: sp.team&.name,
        created_at: sp.created_at.as_json,
        updated_at: sp.updated_at.as_json,
      }
    end

    it 'logs partner_portal_sp_updated event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.sp_updated(changes:)
    end
  end

  describe '#sp_destroyed' do
    let(:name) { 'partner_portal_sp_destroyed' }
    let(:changes) { sp.to_json }

    it 'logs partner_portal_sp_updated event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.sp_destroyed(changes:)
    end
  end

  describe '#team_created' do
    let(:team) { create(:team) }
    let(:name) { 'partner_portal_team_created' }
    let(:changes) { team.to_json }

    it 'logs partner_portal_team_created event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_created(changes:)
    end
  end

  describe '#team_destroyed' do
    let(:team) { create(:team) }
    let(:name) { 'partner_portal_team_destroyed' }
    let(:changes) { team.to_json }

    it 'logs partner_portal_team_destroyed event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_destroyed(changes:)
    end
  end

  describe '#team_membership_created' do
    let(:team_membership) { create(:team_membership) }
    let(:name) { 'partner_portal_team_membership_created' }

    let(:changes) do
      {
        'role_name' => { 'old' => 'old_role', 'new' => 'new_role' },
        'id' => team_membership.id,
        'team_user' => team_membership.user.email,
        'team' => team_membership.team.name,
      }
    end

    it 'logs partner_portal_team_created event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_membership_created(changes:)
    end
  end

  describe '#team_membership_destroyed' do
    let(:team_membership) { create(:team_membership) }
    let(:name) { 'partner_portal_team_membership_destroyed' }

    let(:changes) do
      {
        'role_name' => { 'old' => 'old_role', 'new' => 'new_role' },
        'id' => team_membership.id,
        'team_user' => team_membership.user.email,
        'team' => team_membership.team.name,
      }
    end

    it 'logs partner_portal_team_created event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_membership_destroyed(changes:)
    end
  end

  describe '#team_membership_updated' do
    let(:team_membership) { create(:team_membership) }
    let(:name) { 'partner_portal_team_membership_updated' }
    let(:changes) do
      {
        'role_name' => { 'old' => 'old_role', 'new' => 'new_role' },
        'id' => team_membership.id,
        'team_user' => team_membership.user.email,
        'team' => team_membership.team.name,
      }
    end

    it 'logs partner_portal_team_updated event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_membership_updated(changes:)
    end
  end

  describe '#team_updated' do
    let(:team) { create(:team) }
    let(:name) { 'partner_portal_team_updated' }
    let(:changes) do
      {
        'name' => { 'old' => team.name, 'new' => 'New Team Name' },
        'id' => team.id,
      }
    end

    it 'logs partner_portal_team_updated event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.team_updated(changes:)
    end
  end

  describe '#user_created' do
    let(:new_user) { create(:user) }
    let(:name) { 'partner_portal_user_created' }
    let(:changes) { new_user.to_json }

    it 'logs partner_portal_team_destroyed event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.user_created(changes:)
    end
  end

  describe '#user_destroyed' do
    let(:deleted_user) { create(:user) }
    let(:name) { 'partner_portal_user_destroyed' }
    let(:changes) { deleted_user.to_json }

    it 'logs partner_portal_user_destroyed event' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: { changes: }, name:)
          .deep_stringify_keys)
      end

      log.user_destroyed(changes:)
    end
  end

  describe '#zendesk_response' do
    let(:name) { 'partner_portal_zendesk_response' }
    let(:expected_url) { "https://localhost/service_provider/#{rand(10..1000)}" }
    let(:zendesk_request) { ZendeskRequest.new(user, expected_url, sp) }

    it 'logs a succcess' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(
          crud_properties(event_properties: {
            portal_url: expected_url, status: 'success'
          }, name:).deep_stringify_keys,
        )
      end
      log.zendesk_response(zendesk_request, { status: 'success', ticket_id: 1234 })
    end

    it 'logs errors' do
      # Set up the error object
      error_mock = instance_double(ZendeskErrors)
      expected_unrecoverable_errors = ['Error 1', 'Error 2']
      expected_user_facing_errors = ['Typo in the URL', 'Something else the user can fix']
      expect(error_mock).to receive(:unrecoverable_errors).and_return(expected_unrecoverable_errors)
      expect(error_mock).to receive(:user_facing_errors).and_return(expected_user_facing_errors)

      # Expected output
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj).to include(crud_properties(event_properties: {
          status: 'error',
          portal_url: expected_url,
          errors: {
            unrecoverable_errors: expected_unrecoverable_errors,
            user_facing_errors: expected_user_facing_errors,
          },
        }, name:).deep_stringify_keys)
      end
      log.zendesk_response(zendesk_request, { status: :error, errors: error_mock })
    end
  end

  describe '#exception' do
    # See individual controller specs for integration tests

    it 'logs NotAuthorizedError exceptions' do
      options = {
        query: :TestMethod,
        record: User,
        policy: UserPolicy.new(user, User.new),
      }
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj['properties']['event_properties']).to eq({
          'message' => 'not allowed to UserPolicy#TestMethod User',
          'query' => 'TestMethod',
          'record' => 'User',
          'policy' => 'UserPolicy',
        })
        expect(obj['name']).to eq('partner_portal_unauthorized_access_attempt')
      end

      log.unauthorized_access_attempt(
        Pundit::NotAuthorizedError.new(options),
      )
    end

    it 'logs UnpermittedParameters exceptions' do
      expect(logger).to receive(:info) do |data|
        obj = JSON.parse(data)
        expect(obj['properties']['event_properties']).to match({
          'message' => 'found unpermitted parameters: :one, :two',
          'params' => ['one', 'two'],
        })
        expect(obj['name']).to eq('partner_portal_unpermitted_params_attempt')
      end

      log.unpermitted_params_attempt(
        ActionController::UnpermittedParameters.new([:one, :two]),
      )
    end
  end

  def crud_properties(event_properties:, name:)
    request_attributes.merge({ name:, properties: { event_properties:, path: } })
  end
end
