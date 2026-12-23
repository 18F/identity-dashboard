# frozen_string_literal: true

# The official gem Railtie registers :ses. Replace that class so delivery
# reuses one client and applies the recipient allowlist.
Rails.application.config.to_prepare do
  ActionMailer::Base.add_delivery_method :ses, SesAllowlistDelivery
  ActionMailer::Base.ses_settings = {
    region: IdentityConfig.store.aws_region,
  }
end
