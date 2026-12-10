require 'rails_helper'

RSpec.describe AnalyticsReportStorage::Disk do
  describe '#fetch' do
    it 'pulls the expected file' do
      test_key = '4388/monthly/2025-12-01.json'
      expected_data = Rails.root.join(described_class.default_config[:root], test_key).read

      expect(described_class.new.fetch(test_key)).to eq(expected_data)
    end
  end

  describe '#exist?' do
    it 'is true for a file that is present' do
      expect(described_class.new.exist?('4388/monthly/2025-12-01.json')).to be(true)
    end

    it 'is false for a file that is missing' do
      expect(described_class.new.exist?('4388/weekly/2025-12-01.json')).to be(false)
    end

    it 'is false when the enclosing folder does not exist' do
      expect(described_class.new.exist?('no-such-id/weekly/2025-12-01.json')).to be(false)
    end
  end
end
