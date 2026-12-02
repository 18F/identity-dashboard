require 'rails_helper'

RSpec.describe Analytic do
  let(:analytic) { Analytic.new }
  let(:invalid_service_provider) { nil }
  let(:valid_service_provider) { build(:service_provider, :ready_to_activate) }
  let(:invalid_period_start) { nil }
  let(:valid_period_start) { '2025-12-01' }
  let(:report_data) { nil }

  describe '#uuid' do
    before do
      analytic.date = '2025-12-01'
    end

    it 'returns the UUID of the related config' do
      analytic.config = valid_service_provider
      expect(analytic.uuid).to eq(valid_service_provider.uuid)
    end

    it 'returns nil instead of an error when the config is not present' do
      analytic.config = invalid_service_provider
      expect(analytic.uuid).to eq(nil)
    end
  end

  describe '#valid?' do
    it 'returns true when all checks pass' do
      analytic.config = valid_service_provider
      analytic.date = valid_period_start

      expect(analytic.valid?).to be_truthy
    end

    it 'only has one error when the config is invalid' do
      analytic.config = valid_service_provider
      analytic.config = invalid_service_provider

      expect(analytic.valid?).to be_falsey
      expect(analytic.errors.count).to be(1)
      expect(analytic.errors.full_messages).to eq(
        [I18n.t('reports.errors.generic')],
      )
    end

    it 'only has one error when the date is invalid' do
      analytic.config = invalid_service_provider
      analytic.config = valid_service_provider

      expect(analytic.valid?).to be_falsey
      expect(analytic.errors.count).to be(1)
      expect(analytic.errors.full_messages).to eq(['Date is invalid'])
    end
  end

  describe '#months_ago' do
    context 'when the date is a valid string' do
      before do
        analytic.config = valid_service_provider
        analytic.date = '2026-12-01'
      end

      it 'updates the date' do
        expect(analytic.months_ago(1).date).to eq(Date.parse('2026-11-01'))
        expect(analytic.months_ago(14).date).to eq(Date.parse('2025-10-01'))
      end

      it 'retains the config' do
        expect(analytic.months_ago(1).config).to eq(analytic.config)
        expect(analytic.months_ago(14).config).to eq(analytic.config)
      end
    end

    context 'when the date is a `Date`' do
      let(:test_date) { Time.zone.today.beginning_of_month }

      before do
        analytic.date = test_date
      end

      it 'updates the date' do
        expect(analytic.months_ago(1).date).to eq(test_date.months_ago(1))
        random_amount = rand(1..30)
        expect(analytic.months_ago(random_amount).date).to eq(test_date.months_ago(random_amount))
      end

      it 'retains the config' do
        expect(analytic.months_ago(1).config).to eq(analytic.config)
        random_amount = rand(1..30)
        expect(analytic.months_ago(random_amount).config).to eq(analytic.config)
      end
    end

    context 'when the date is invald' do
      let(:invalid_date) { [nil, rand(1..10000).to_s].sample }
      let(:start_date) { Date.parse('2026-03-01') }

      before do
        analytic.date = invalid_date
        analytic.config = valid_service_provider
        allow(Reports).to receive(:available_dates)
          .with([valid_service_provider])
          .and_return([start_date])
      end

      it 'uses the date from ::Reports' do
        expect(analytic.months_ago(1).date).to eq(start_date.months_ago(1))
        random_amount = rand(1..30)
        expect(analytic.months_ago(random_amount).date).to eq(start_date.months_ago(random_amount))
      end

      it 'retains the config' do
        expect(analytic.months_ago(1).config).to eq(analytic.config)
        random_amount = rand(1..30)
        expect(analytic.months_ago(random_amount).config).to eq(analytic.config)
      end
    end
  end
end
