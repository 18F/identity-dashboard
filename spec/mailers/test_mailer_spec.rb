require 'rails_helper'

RSpec.describe TestMailer do
  let(:recipient) { 'partner@example.com' }
  let(:sent_at) { Time.zone.parse('2026-10-29 16:09:55 UTC') }
  let(:mail) { described_class.test_email(to: recipient) }

  before { travel_to(sent_at) }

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

  it 'attaches the Login.gov logo inline' do
    logo = mail.attachments['logo.png']

    expect(logo).to be_present
    expect(logo.inline?).to be true
    expect(mail.html_part.body.to_s).to include(logo.url)
  end

  it 'shows Partner Portal with a Sandbox badge in the HTML header' do
    html = mail.html_part.body.to_s

    expect(html).to include(t('mailer.partner_portal'))
    expect(html).to include(t('mailer.environment_sandbox'))
    expect(html).to include('bgcolor="#E21D3E"')
  end

  it 'wraps the HTML body in the shared mailer chrome' do
    html = mail.html_part.body.to_s

    expect(html).to include(t('mailer.no_reply'))
    expect(html).to include('https://partners.login.gov/hc/en-us/requests/new')
    expect(html).to include('https://www.login.gov')
    expect(html).to include('https://www.login.gov/policy/')
    expect(html).to include(t('mailer.sent_at', formatted_timestamp: sent_at.iso8601(6)))
    expect(html).to_not include('.svg')
  end

  it 'embeds the email CSS in the HTML part' do
    html = mail.html_part.body.to_s

    expect(html).to include('<style type="text/css">')
    expect(html).to include('background-color: #ebf3fa')
    expect(html).to include('.portal-name')
    expect(html).to include('.environment-badge')
    expect(html).to include('.summary-lead')
    expect(html).to_not include('stylesheet')
    expect(html).to_not include('font:15px courier')
  end

  it 'wraps the text body in the shared mailer chrome' do
    text = mail.text_part.body.to_s

    expect(text).to start_with("#{t('mailer.portal_name_sandbox')}\n")
    expect(text).to include(t('mailer.no_reply'))
    expect(text).to include('https://partners.login.gov/hc/en-us/requests/new')
    expect(text).to include(t('mailer.about'))
    expect(text).to include('https://www.login.gov')
    expect(text).to include(t('mailer.privacy_policy'))
    expect(text).to include('https://www.login.gov/policy/')
    expect(text).to include(t('mailer.sent_at', formatted_timestamp: sent_at.iso8601(6)))
  end

  it 'delivers with the test delivery method' do
    expect { mail.deliver_now }.to change { ActionMailer::Base.deliveries.size }.by(1)
  end
end
