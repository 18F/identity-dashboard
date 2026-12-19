require 'rails_helper'

describe 'Mailer previews' do
  it 'renders the HTML body in a viewport-filling iframe' do
    get '/rails/mailers/test_mailer/test_email'

    expect(response).to have_http_status(:ok)
    expect(response.body).to start_with('<!DOCTYPE html>')
    expect(response.body).to include('class="mailer-preview"')
    expect(response.body).to include('class="mailer-preview__body"')
    expect(response.body).to include('<style>')
    expect(response.body).to include('<script>')
    expect(response.body).to_not include('mailer-preview.css')
    expect(response.body).to_not include('mailer-preview.js')
    expect(response.body).to include('name="messageBody"')
    expect(response.body).to include('Open HTML in new tab')
  end

  it 'allows inline preview assets only on the mailer preview' do
    get '/rails/mailers/test_mailer/test_email'

    preview_style = response.headers['Content-Security-Policy'][/style-src [^;]*/]
    preview_script = response.headers['Content-Security-Policy'][/script-src [^;]*/]
    expect(preview_style).to include("'unsafe-inline'")
    expect(preview_script).to include("'unsafe-inline'")

    get '/'

    app_style = response.headers['Content-Security-Policy'][/style-src [^;]*/]
    expect(app_style).to_not include('unsafe-inline')
  end

  it 'serves the HTML part as a full page' do
    get '/rails/mailers/test_mailer/test_email', params: { part: 'text/html' }

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('text/html')
    expect(response.body).to include('Login.gov Partner Portal test email')
    expect(response.body).to include(t('mailer.no_reply'))
  end
end
