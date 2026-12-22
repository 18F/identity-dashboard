# frozen_string_literal: true

require 'aws-sdk-ses'

##
# ActionMailer delivery method for SES, matching identity-idp.
# Inspired by https://github.com/drewblas/aws-ses
#
module Aws
  module SES
    # Delivers an Action Mailer message with the SES SendRawEmail API.
    class Base
      SES_CLIENT_POOL = ConnectionPool.new(size: IdentityConfig.store.aws_ses_client_pool_size) do
        # https://docs.aws.amazon.com/sdk-for-ruby/v3/developer-guide/timeout-duration.html
        Aws::SES::Client.new(
          region: IdentityConfig.store.aws_region,
          retry_limit: 3,
          retry_backoff: ->(_context) { sleep(1) },
          instance_profile_credentials_timeout: 1, # defaults to 1 second
          instance_profile_credentials_retries: 5, # defaults to 0 retries
        )
      end.freeze

      def initialize(settings = nil)
        @client = settings[:client] if settings.is_a?(Hash)
      end

      def deliver(mail)
        params = delivery_params(mail)
        return if params.nil?

        response = with_client do |client|
          client.send_raw_email(params)
        end

        mail.header[:ses_message_id] = response.message_id
        response
      end

      alias deliver! deliver

      private

      def with_client(&)
        return yield @client if @client

        SES_CLIENT_POOL.with(&)
      end

      def delivery_params(mail)
        # Read recipients before serializing. The raw message omits BCC.
        destinations = permitted_destinations(mail)
        return if destinations.nil?

        params = {
          raw_message: { data: mail.to_s },
          destinations:,
        }
        configuration_set_name = IdentityConfig.store.ses_configuration_set_name
        params[:configuration_set_name] = configuration_set_name if configuration_set_name.present?
        params
      end

      def permitted_destinations(mail)
        recipients = mail_recipients(mail)
        entries = allowlist_entries
        return recipients if entries.empty?

        allowed, skipped = recipients.partition do |recipient|
          recipient_allowed?(recipient, entries)
        end
        log_skipped_recipients(skipped)
        allowed.presence
      end

      def mail_recipients(mail)
        Array(mail.to) + Array(mail.cc) + Array(mail.bcc)
      end

      def allowlist_entries
        Array(IdentityConfig.store.email_recipient_allowlist).filter_map do |entry|
          entry.to_s.strip.downcase.presence
        end
      end

      def recipient_allowed?(recipient, entries)
        address = recipient.to_s.strip.downcase
        return true if entries.include?(address)

        domain = address.split('@', 2)[1]
        domain.present? && entries.include?(domain)
      end

      def log_skipped_recipients(recipients)
        recipients.each do |recipient|
          Rails.logger.info("SES skipped recipient not on the allowlist: #{recipient}")
        end
      end
    end
  end
end
