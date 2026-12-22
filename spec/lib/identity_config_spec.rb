require 'rails_helper'

RSpec.describe IdentityConfig do
  describe 'config key order' do
    it 'registers keys in alphabetical order' do
      keys = Identity::Hostdata.config_builder.key_types.keys.map(&:to_s)

      expect(keys).to eq(keys.sort)
    end
  end
end
