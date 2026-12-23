require 'rails_helper'

RSpec.describe EmailRecipientAllowlist do
  describe '.permitted' do
    it 'returns every recipient when the allowlist is empty' do
      allow(IdentityConfig.store).to receive(:email_recipient_allowlist).and_return([])

      expect(described_class.permitted(['a@example.com', 'b@other.com'])).to eq(
        ['a@example.com', 'b@other.com'],
      )
    end

    it 'keeps exact domains and full addresses' do
      allow(IdentityConfig.store).to receive(:email_recipient_allowlist).and_return(
        ['gsa.gov', 'qa-tester@example.com'],
      )
      allow(Rails.logger).to receive(:info)

      expect(
        described_class.permitted(
          ['person@gsa.gov', 'person@sub.gsa.gov', 'qa-tester@example.com'],
        ),
      ).to eq(['person@gsa.gov', 'qa-tester@example.com'])
    end
  end
end
