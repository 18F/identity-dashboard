require 'rails_helper'

RSpec.describe TestMailer do
  let(:recipient) { 'partner@example.com' }
  let(:mail) { described_class.test_email(to: recipient) }

  it 'sends to the given address from the configured sender' do
    expect(mail.to).to eq([recipient])
    expect(mail.from).to eq([IdentityConfig.store.email_from])
    expect(mail[:from].display_names).to eq([IdentityConfig.store.email_from_display_name])
  end

  it 'renders the subject and both bodies' do
    expect(mail.subject).to eq('Login.gov Partner Portal test email')
    expect(mail.text_part.body.to_s).to include('test email from the Login.gov Partner Portal')
    expect(mail.html_part.body.to_s).to include('test email from the Login.gov Partner Portal')
  end

  it 'delivers with the test delivery method' do
    expect { mail.deliver_now }.to change { ActionMailer::Base.deliveries.size }.by(1)
  end
end
