# frozen_string_literal: true

# Filters SES recipients with IdentityConfig.store.email_recipient_allowlist.
# An empty list delivers to every recipient. Entries are domains or full addresses.
class EmailRecipientAllowlist
  def self.permitted(recipients)
    new(recipients).permitted
  end

  def initialize(recipients)
    @recipients = recipients
  end

  def permitted
    return @recipients if entries.empty?

    allowed, skipped = @recipients.partition { |recipient| allowed?(recipient) }
    log_skipped(skipped)
    allowed
  end

  private

  def entries
    @entries ||= Array(IdentityConfig.store.email_recipient_allowlist).filter_map do |entry|
      entry.to_s.strip.downcase.presence
    end
  end

  def allowed?(recipient)
    address = recipient.to_s.strip.downcase
    return true if entries.include?(address)

    domain = address.split('@', 2)[1]
    domain.present? && entries.include?(domain)
  end

  def log_skipped(recipients)
    recipients.each do |recipient|
      Rails.logger.info("SES skipped recipient not on the allowlist: #{recipient}")
    end
  end
end
