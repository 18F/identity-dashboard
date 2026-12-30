require 'rails_helper'

RSpec.describe 'layouts/mailer.html.erb' do
  let(:subject_line) { 'Login.gov Partner Portal test email' }
  let(:message) { instance_double(Mail::Message, subject: subject_line) }
  let(:logo) { instance_double(Mail::Part, url: 'cid:logo.png@test.mail') }
  let(:prod_like_env) { false }

  before do
    allow(IdentityConfig.store).to receive(:prod_like_env).and_return(prod_like_env)
    view.extend(MailerHelper)
    without_partial_double_verification do
      allow(view).to receive(:message).and_return(message)
      allow(view).to receive(:attachments).and_return({ 'logo.png' => logo })
    end
    render template: 'layouts/mailer'
  end

  it 'includes the message subject as the title' do
    expect(rendered).to have_title subject_line
  end

  it 'includes the app logo with Login.gov alt text' do
    expect(rendered).to have_css("img[src='cid:logo.png@test.mail']")
    expect(rendered).to have_css("img[alt='#{t('mailer.logo')}']")
  end

  it 'keeps the Partner Portal lockup close under the logo' do
    expect(rendered).to have_css('img[style*="display: block"]')
    expect(rendered).to have_css('.portal-name[style*="padding: 2px 8px 0 0"]')
    expect(rendered).to have_css('td[style*="padding-top: 2px"]')
    expect(rendered).to include('padding: 2px 8px 0 0')
    expect(rendered).to_not include('padding: 8px 8px 0 0')
    expect(rendered).to_not include('padding-top: 8px')
  end

  it 'does not use an SVG image' do
    expect(rendered).to_not have_css('img[src$=".svg"]')
  end

  it 'does not include the design-mockup star' do
    expect(rendered).to_not have_css('[class*="star"]')
    expect(rendered).to_not include('★')
  end

  it 'includes a request to not reply to this message' do
    expect(rendered).to have_content(t('mailer.no_reply'))
  end

  it 'includes the support text and help desk link' do
    expect(rendered).to have_content('If you need help, visit')
    expect(rendered).to have_link(
      'partners.login.gov/hc/en-us/requests/new',
      href: 'https://partners.login.gov/hc/en-us/requests/new',
    )
  end

  it 'includes a link to About Login.gov' do
    expect(rendered).to have_link(
      t('mailer.about'),
      href: 'https://www.login.gov',
    )
  end

  it 'includes a link to the privacy policy' do
    expect(rendered).to have_link(
      t('mailer.privacy_policy'),
      href: 'https://www.login.gov/policy/',
    )
  end

  it 'includes a sent-at timestamp' do
    expect(rendered).to have_content('Sent at')
  end

  it 'includes the message subject as a heading' do
    expect(rendered).to have_css('h1', text: subject_line)
    expect(rendered).to have_css('h1[style*="font-size: 28px"]')
  end

  it 'does not include the Gmail non-breaking-space spacer' do
    expect(rendered).to_not include('font:15px courier')
    expect(rendered).to_not include('&#xA0;')
  end

  it 'embeds the email CSS in the layout instead of linking a stylesheet' do
    expect(rendered).to include('<style type="text/css">')
    expect(rendered).to include('background-color: #ebf3fa')
    expect(rendered).to include('.portal-name')
    expect(rendered).to include('.environment-badge')
    expect(rendered).to include('.summary-lead')
    expect(rendered).to include('max-width: 580px')
    expect(rendered).to_not include('stylesheet')
  end

  context 'when prod_like_env is false' do
    it 'shows Partner Portal with a Sandbox badge' do
      expect(rendered).to have_css('.portal-name', text: t('mailer.partner_portal'))
      expect(rendered).to have_css('.environment-badge', text: t('mailer.environment_sandbox'))
      expect(rendered).to have_css('.environment-badge[bgcolor="#E21D3E"]')
      expect(rendered).to_not have_css(
        '.environment-badge',
        text: t('mailer.environment_production'),
      )
    end
  end

  context 'when prod_like_env is true' do
    let(:prod_like_env) { true }

    it 'shows Partner Portal with a Production badge' do
      expect(rendered).to have_css('.portal-name', text: t('mailer.partner_portal'))
      expect(rendered).to have_css('.environment-badge', text: t('mailer.environment_production'))
      expect(rendered).to have_css('.environment-badge[bgcolor="#112E51"]')
      expect(rendered).to_not have_css(
        '.environment-badge',
        text: t('mailer.environment_sandbox'),
      )
    end
  end
end
