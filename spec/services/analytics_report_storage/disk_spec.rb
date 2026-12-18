require 'rails_helper'

RSpec.describe AnalyticsReportStorage::Disk do
  describe '#fetch' do
    it 'pulls the expected file' do
      test_key = '4388/monthly/2025-12-01.json'
      expected_data = Rails.root.join(described_class.default_config[:root], test_key).read

      expect(described_class.new.fetch(test_key)).to eq(expected_data)
    end
  end

  describe '#folder_exist?' do
    it 'is true for a folder that is present' do
      expect(described_class.new.folder_exist?('v2/4388/weekly')).to be(true)
    end

    it 'is false for an issuer with no weekly folder' do
      expect(described_class.new.folder_exist?('v2/1939/weekly')).to be(false)
    end

    it 'is false for an unknown issuer' do
      expect(described_class.new.folder_exist?('v2/no-such-id/weekly')).to be(false)
    end

    it 'is false when given a file rather than a folder' do
      expect(described_class.new.folder_exist?('v2/4388/monthly/2025-12-01.json')).to be(false)
    end
  end
end
