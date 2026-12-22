require 'rails_helper'

RSpec.describe Aws::SES::Base do
  let(:mail) do
    Mail.new(
      to: 'asdf@example.com',
      cc: 'ghjk@example.com',
      body: 'asd f1234',
    )
  end
  let(:ses_response) do
    Aws::SES::Types::SendRawEmailResponse.new(message_id: '123abc')
  end
  let(:ses_client) { instance_double(Aws::SES::Client) }

  subject(:delivery_method) { described_class.new(client: ses_client) }

  before do
    allow(IdentityConfig.store).to receive(:email_recipient_allowlist).and_return([])
    allow(ses_client).to receive(:send_raw_email).and_return(ses_response)
  end

  it 'is registered as the :ses delivery method' do
    expect(ActionMailer::Base.delivery_methods[:ses]).to eq(described_class)
  end

  describe '#deliver!' do
    it 'sends the message to the correct recipients' do
      raw_mail_data = mail.to_s

      delivery_method.deliver!(mail)

      expect(ses_client).to have_received(:send_raw_email).with(
        raw_message: {
          data: raw_mail_data,
        },
        destinations: ['asdf@example.com', 'ghjk@example.com'],
      )
    end

    it 'includes the configuration_set_name when it is configured' do
      allow(IdentityConfig.store).to receive(:ses_configuration_set_name).and_return('abc')
      raw_mail_data = mail.to_s

      delivery_method.deliver!(mail)

      expect(ses_client).to have_received(:send_raw_email).with(
        raw_message: {
          data: raw_mail_data,
        },
        configuration_set_name: 'abc',
        destinations: ['asdf@example.com', 'ghjk@example.com'],
      )
    end

    it 'sets the message id on the mail argument' do
      delivery_method.deliver!(mail)
      expect(mail.header['ses-message-id'].value).to eq('123abc')
    end

    it 'includes BCC recipients in destinations' do
      mail = Mail.new(
        to: 'to@example.com',
        cc: 'cc@example.com',
        bcc: 'bcc@example.com',
        body: 'body123',
      )
      raw_mail_data = mail.to_s

      delivery_method.deliver!(mail)

      expect(ses_client).to have_received(:send_raw_email).with(
        raw_message: { data: raw_mail_data },
        destinations: ['to@example.com', 'cc@example.com', 'bcc@example.com'],
      )
    end

    context 'when an allowlist is configured' do
      before do
        allow(IdentityConfig.store).to receive(:email_recipient_allowlist).and_return(
          ['gsa.gov', 'qa-tester@example.com'],
        )
        allow(Rails.logger).to receive(:info)
      end

      it 'delivers only matching domains and listed full addresses' do
        mail = Mail.new(
          to: ['person@gsa.gov', 'person@notgsa.gov', 'other@example.com'],
          cc: 'person@sub.gsa.gov',
          bcc: 'qa-tester@example.com',
          body: 'body123',
        )
        raw_mail_data = mail.to_s

        delivery_method.deliver!(mail)

        expect(ses_client).to have_received(:send_raw_email).with(
          raw_message: { data: raw_mail_data },
          destinations: ['person@gsa.gov', 'qa-tester@example.com'],
        )
        expect(Rails.logger).to have_received(:info).with(
          'SES skipped recipient not on the allowlist: person@notgsa.gov',
        )
        expect(Rails.logger).to have_received(:info).with(
          'SES skipped recipient not on the allowlist: person@sub.gsa.gov',
        )
        expect(Rails.logger).to have_received(:info).with(
          'SES skipped recipient not on the allowlist: other@example.com',
        )
      end

      it 'matches domains and addresses regardless of case or surrounding space' do
        allow(IdentityConfig.store).to receive(:email_recipient_allowlist).and_return(
          [' GSA.GOV ', 'QA-Tester@Example.com'],
        )
        mail = Mail.new(
          to: 'Person@GSA.gov',
          bcc: 'qa-tester@example.com',
          body: 'body123',
        )

        delivery_method.deliver!(mail)

        expect(ses_client).to have_received(:send_raw_email).with(
          hash_including(
            destinations: ['Person@GSA.gov', 'qa-tester@example.com'],
          ),
        )
      end

      it 'does not call SES when every recipient is off the allowlist' do
        mail = Mail.new(to: 'person@example.com', body: 'body123')

        delivery_method.deliver!(mail)

        expect(ses_client).to_not have_received(:send_raw_email)
        expect(mail.header['ses-message-id']).to be_nil
        expect(Rails.logger).to have_received(:info).with(
          'SES skipped recipient not on the allowlist: person@example.com',
        )
      end
    end

    context 'when Action Mailer constructs the delivery method' do
      subject(:delivery_method) { described_class.new({}) }

      around do |example|
        described_class::SES_CLIENT_POOL.reload { |_client| nil }
        example.run
      ensure
        described_class::SES_CLIENT_POOL.reload { |_client| nil }
      end

      before do
        allow(Aws::SES::Client).to receive(:new).and_return(ses_client)
      end

      it 'sends through a client created for the pool' do
        delivery_method.deliver!(mail)

        expect(Aws::SES::Client).to have_received(:new)
        expect(ses_client).to have_received(:send_raw_email)
      end
    end
  end
end
