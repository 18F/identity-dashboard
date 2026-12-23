# frozen_string_literal: true

# SES delivery using the official ActionMailer client, plus the recipient allowlist.
class SesAllowlistDelivery < Aws::ActionMailer::SES::Mailer
  def self.ses_client
    @ses_client ||= Aws::SES::Client.new(region: IdentityConfig.store.aws_region)
  end

  def initialize(settings = {})
    settings = (settings || {}).dup
    settings[:ses_client] ||= self.class.ses_client
    super
  end

  def deliver!(message)
    destinations = EmailRecipientAllowlist.permitted(Array(message.smtp_envelope_to))
    return if destinations.blank?

    response = @client.send_raw_email(delivery_params(message, destinations))
    message.header[:ses_message_id] = response.message_id
    response
  end

  private

  def delivery_params(message, destinations)
    params = {
      raw_message: { data: message.to_s },
      source: message.smtp_envelope_from,
      destinations:,
    }
    configuration_set_name = IdentityConfig.store.ses_configuration_set_name
    params[:configuration_set_name] = configuration_set_name if configuration_set_name.present?
    params
  end
end
