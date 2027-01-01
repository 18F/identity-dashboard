require 'rails_helper'

describe ServiceConfigWizardHelper do
  describe '#accessible_label' do
    let(:model) { WizardStep.new(step_name: 'logo_and_cert') }
    let(:form) { instance_double(SimpleForm::FormBuilder, object: model) }

    it 'returns the label when the field has no error' do
      expect(helper.accessible_label(form, 'Choose a file', :logo_file)).to eq('Choose a file')
    end

    it 'adds the first error for screen readers' do
      model.errors.add(:logo_file, 'must be less than 50kB')

      html = helper.accessible_label(form, 'Choose a file', :logo_file)

      expect(html).to be_html_safe
      expect(html).to start_with('Choose a file')
      hidden = Nokogiri::HTML.fragment(html).at_css('p.usa-sr-only')
      expect(hidden.text.squish).to eq(', Error: must be less than 50kB')
    end

    it 'shows a file name with markup in the error as text' do
      model.errors.add(:logo_file, 'The file you uploaded (<b>logo</b>.gif) is not a PNG or SVG')

      html = helper.accessible_label(form, 'Choose a file', :logo_file)

      expect(html).to include('(&lt;b&gt;logo&lt;/b&gt;.gif)')
      expect(html).to_not include('<b>')
    end

    it 'keeps an ampersand in a URL as typed' do
      model.errors.add(:acs_url, 'https://a&lt;b.gov has an invalid host')

      html = helper.accessible_label(form, 'Assertion Consumer Service URL', :acs_url)
      hidden = Nokogiri::HTML.fragment(html).at_css('p.usa-sr-only')

      expect(hidden.text.squish).to eq(', Error: https://a&lt;b.gov has an invalid host')
    end

    it 'shows a URL with markup in the error as text' do
      model.errors.add(:acs_url, 'https://a"b<i>.gov has an invalid host')

      html = helper.accessible_label(form, 'Assertion Consumer Service URL', :acs_url)

      expect(html).to include('https://a&quot;b&lt;i&gt;.gov has an invalid host')
      expect(html).to_not include('<i>')
    end
  end
end
