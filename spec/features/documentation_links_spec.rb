require 'rails_helper'

# These links go to sections of the developer docs (identity-dev-docs) that exist today.
feature 'Links to the developer documentation' do
  let(:user) { create(:user, :partner_admin) }

  before do
    login_as(user)
  end

  scenario 'the SAML tool error links to the authentication request section' do
    visit tools_saml_request_path
    fill_in 'Auth URL', with: 'bad input'
    click_on 'Validate'

    expect(page).to have_content('Invalid XML')
    expect(page).to have_link(
      'our documentation',
      href: '/documentation?destination=saml/authentication/#authentication-request',
    )
  end

  scenario 'the logo hint links to the agency logo page' do
    visit new_service_provider_path

    expect(page).to have_link(
      'guidelines',
      href: '/documentation?destination=user-experience/agency-logo/',
    )
  end

  scenario 'the IAA number hint links to the IAA section' do
    expect(I18n.t('service_provider_form.zendesk_ticket.iaa_number.hint_html')).to include(
      "href='/documentation?destination=production/#confirm-interagency-agreement-iaa'",
    )
  end

  scenario 'the page for a logo that is too large links to the logo specifications' do
    expect(Rails.public_path.join('413_logo.html').read).to include(
      'https://developers.login.gov/user-experience/agency-logo/#agency-logo-specifications',
    )
  end
end
