require 'rails_helper'

RSpec.describe MailerHelper do
  describe '#portal_environment_name' do
    it 'returns Sandbox when prod_like_env is false' do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(false)

      expect(portal_environment_name).to eq(t('mailer.environment_sandbox'))
    end

    it 'returns Production when prod_like_env is true' do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)

      expect(portal_environment_name).to eq(t('mailer.environment_production'))
    end
  end

  describe '#portal_environment_color' do
    it 'returns the sandbox badge color when prod_like_env is false' do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(false)

      expect(portal_environment_color).to eq('#E21D3E')
    end

    it 'returns the production badge color when prod_like_env is true' do
      allow(IdentityConfig.store).to receive(:prod_like_env).and_return(true)

      expect(portal_environment_color).to eq('#112E51')
    end
  end
end
