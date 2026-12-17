require 'rails_helper'

describe Report::CSV do
  let(:test_data) do
    {
      'count_blocked_attempted_fraud' => rand(1..1000),
      'count_blocked_identity_not_found' => rand(1..1000),
      'count_suspicious_phone' => rand(1..1000),
      'count_blocked_authentic_drivers_license' => rand(1..1000),
      # fraud review queue keys
      'count_device_behavior_fraud_signals' => rand(1..1000),
      'count_pass_via_lg99' => rand(1..1000),
      # A valid key that is not a fraud key, so should get skipped over
      'count_preverified_users' => rand(1..1000),
    }
  end
  let(:mock_reports) do
    mock = instance_double(Reports)
    allow(mock).to receive(:data).and_return(test_data)
    mock
  end

  subject { described_class.new(mock_reports) }

  describe '#column' do
    it 'return information about the relevant column' do
      expect(subject.column['count_blocked_attempted_fraud']).to eq({
        category: 'Identity Verification',
        header: I18n.t('reports.count_blocked_attempted_fraud'),
        description: I18n.t('reports.descriptions.count_blocked_attempted_fraud'),
        data: test_data['count_blocked_attempted_fraud'],
      })
    end
  end

  describe '#data_for' do
    it 'returns the the data from the relevant column' do
      key = test_data.keys.sample
      expect(subject.data_for(key)).to eq(test_data[key])
    end
  end

  context 'with missing data' do
    let(:test_data) { {} }

    it 'returns empty string from #data_for' do
      expect(subject.data_for('count_blocked_attempted_fraud')).to eq('')
    end
  end
end
