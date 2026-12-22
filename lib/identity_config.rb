# Application config store
class IdentityConfig
  class << self
    attr_reader :store
  end

  def self.build_store(app_root:, rails_env:)
    # rubocop:disable Metrics/BlockLength
    Identity::Hostdata.load_config!(app_root:, rails_env:) do |config|
      #  ______________________________________
      # / Adding something new in here? Please \
      # \ keep methods sorted alphabetically.  /
      #  --------------------------------------
      #                                   /
      #           _.---._    /\\         /
      #        ./'       "--`\//        /
      #      ./              o \       /
      #     /./\  )______   \__ \
      #    ./  / /\ \   | \ \  \ \
      #       / /  \ \  | |\ \  \7
      #        "     "    "  "
      config.add(:admin_email, type: :string)
      config.add(:api_token_required_enabled, type: :boolean)
      config.add(:asset_host, type: :string)
      config.add(:assets_version, type: :string)
      config.add(:auto_account_creation_tlds, type: :string)
      config.add(:aws_logo_bucket, type: :string)
      config.add(:aws_region, type: :string)
      config.add(:aws_reports_bucket, type: :string)
      # The `aws_reports_path` value has to agree with what the reports team and platform team set
      config.add(:aws_reports_path, type: :string, allow_nil: true)
      config.add(:aws_ses_client_pool_size, type: :integer)
      config.add(:certificate_expiration_warning_period, type: :integer)
      config.add(:dashboard_api_token, type: :string)
      config.add(:db_pool, type: :integer)
      # :test keeps mail in ActionMailer::Base.deliveries. :ses sends through AWS SES.
      config.add(:development_mailer_deliver_method, type: :symbol, enum: [:test, :ses])
      config.add(:devise_timeout_minutes, type: :integer)
      # Production sends through SES unless this is true. Other environments default to true.
      config.add(:disable_email_sending, type: :boolean)
      config.add(:dp_reaping_frequency, type: :integer)
      config.add(:email_from, type: :string)
      config.add(:email_from_display_name, type: :string)
      # Empty delivers to every recipient. Otherwise each entry is a domain
      # (gsa.gov) or one full address (qa-tester@example.com).
      config.add(:email_recipient_allowlist, type: :comma_separated_string_list)
      config.add(:event_log_filename, type: :string)
      config.add(:idp_sp_url, type: :string)
      config.add(:idp_url, type: :string)
      # The local_reports_folder is mainly for local developer environments
      # or other non-prod environments where we want to test the reports feature without
      # requiring a new S3 bucket. In production, it should not be set.
      config.add(:local_reports_folder, type: :string, allow_nil: true)
      config.add(:mailer_domain, type: :string)
      config.add(:newrelic_license_key, type: :string)
      config.add(:post_logout_redirect_uri, type: :string)
      config.add(:prod_like_env, type: :boolean)
      config.add(:rack_timeout_service_timeout_seconds, type: :integer)
      config.add(:redis_pool_size, type: :integer)
      config.add(:redis_url, type: :string)
      # Day of the month on which the previous month's report becomes available
      config.add(:report_turnover_day, type: :integer)
      config.add(:requests_per_ip_limit, type: :integer)
      config.add(:requests_per_ip_period, type: :integer)
      config.add(:salesforce_consumer_key, type: :string, allow_nil: true)
      config.add(:salesforce_consumer_secret, type: :string, allow_nil: true)
      config.add(:salesforce_instance_url, type: :string, allow_nil: true)
      config.add(:saml_sp_issuer, type: :string)
      config.add(:saml_sp_private_key, type: :string)
      config.add(:saml_sp_private_key_password, type: :string)
      config.add(:secret_key_base, type: :string)
      config.add(:serve_static_files, type: :boolean)
      # Optional SES configuration set. Blank sends without one.
      config.add(:ses_configuration_set_name, type: :string)
      config.add(:use_zendesk_modal_form, type: :boolean)
      config.add(:users_per_page, type: :integer)
    end
    @store = Identity::Hostdata.config
    # rubocop:enable Metrics/BlockLength
  end
end
