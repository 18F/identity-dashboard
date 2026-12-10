require 'rails_helper'

describe Reports do
  before { Rails.cache.clear }

  let(:sp) { build(:service_provider) }
  let(:logingov_admin) { create(:user, :logingov_admin) }

  context 'using local files for test data' do
    before do
      # Ensure the S3 config is invalid so the tests use the files on disk
      allow(IdentityConfig.store).to receive(:aws_reports_bucket).and_return(nil)
    end

    it 'works with test data' do
      analytic = Analytic.new
      analytic.config = build(
        :service_provider, issuer: 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test'
      )
      analytic.date = '2025-12-01'
      subject = described_class.new(analytic)
      expect(subject.data['count_newly_proofed_users']).to eq(83)
      expect(subject.data['count_preverified_users']).to eq(20)
    end

    it 'reads weekly data from the weekly folder' do
      analytic = Analytic.new
      analytic.config = build(
        :service_provider, issuer: 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test'
      )
      analytic.date = '2026-07-06'
      subject = described_class.new(analytic, cadence: :weekly)

      expect(subject.weekly?).to be(true)
      expect(subject.time_interval_size).to eq('week')
      expect(subject.formatted_period_start_date).to eq('2026-07-06')
      expect(subject.data['count_active_users']).to eq(16209)
    end

    it 'keys weekly data by the start of the week, not the given day' do
      analytic = Analytic.new
      analytic.config = build(
        :service_provider, issuer: 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test'
      )
      # A Thursday inside the week starting 2026-07-06
      analytic.date = '2026-07-09'
      subject = described_class.new(analytic, cadence: :weekly)

      expect(subject.formatted_period_start_date).to eq('2026-07-06')
    end

    it 'has no data when the issuer publishes no weekly report for that week' do
      analytic = Analytic.new
      analytic.config = build(
        :service_provider, issuer: 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test'
      )
      analytic.date = '2025-12-01'
      subject = described_class.new(analytic, cadence: :weekly)

      expect(subject.has_raw_data?).to be(false)
      expect(subject.data).to eq({})
    end

    it 'has no data when the issuer has no weekly folder at all' do
      analytic = Analytic.new
      # 1939 has monthly reports but no weekly folder
      analytic.config = build(
        :service_provider, issuer: 'urn:gov:gsa:openidconnect.profiles:sp:sso:gsa:jonathan_demo'
      )
      analytic.date = '2026-04-01'
      subject = described_class.new(analytic, cadence: :weekly)

      expect(subject.has_raw_data?).to be(false)
      expect(subject.data).to eq({})
    end
  end

  describe '.available_dates' do
    context 'when reports are backed by S3' do
      before do
        allow(IdentityConfig.store).to receive(:aws_reports_bucket).and_return('bucket')
        allow(IdentityConfig.store).to receive(:aws_reports_path).and_return('prefix')
      end

      it 'returns monthly dates from the month after created_at through last month' do
        travel_to Date.new(2026, 3, 15) do
          sp = build(:service_provider, issuer: 'issuer_one', created_at: Date.new(2025, 12, 10))

          expect(described_class.available_dates([sp])).to eq(
            'issuer_one' => %w[2026-02-01 2026-01-01],
          )
        end
      end

      it 'floors at EARLIEST_REPORT_DATE for service providers created before it' do
        travel_to Date.new(2025, 12, 15) do
          sp = build(:service_provider, issuer: 'issuer_two', created_at: Date.new(2024, 1, 1))

          expect(described_class.available_dates([sp])).to eq(
            'issuer_two' => %w[2025-11-01 2025-10-01],
          )
        end
      end

      it 'returns no dates when the service provider has not completed its first full month' do
        travel_to Date.new(2026, 3, 15) do
          sp = build(:service_provider, issuer: 'issuer_three', created_at: Date.new(2026, 3, 1))

          expect(described_class.available_dates([sp])).to eq('issuer_three' => [])
        end
      end

      it 'keys the result by issuer for multiple service providers' do
        travel_to Date.new(2026, 1, 15) do
          sp1 = build(:service_provider, issuer: 'issuer_one', created_at: Date.new(2025, 10, 1))
          sp2 = build(:service_provider, issuer: 'issuer_two', created_at: Date.new(2025, 11, 20))

          result = described_class.available_dates([sp1, sp2])

          expect(result.keys).to contain_exactly('issuer_one', 'issuer_two')
          expect(result['issuer_two']).to eq(['2025-12-01'])
        end
      end
    end

    context 'when reports are backed by local disk' do
      before { allow(IdentityConfig.store).to receive(:aws_reports_bucket).and_return(nil) }

      it 'ignores created_at and returns all dates back to EARLIEST_REPORT_DATE' do
        travel_to Date.new(2026, 1, 15) do
          sp = build(:service_provider, issuer: 'issuer_one', created_at: Date.new(2026, 1, 1))

          expect(described_class.available_dates([sp])).to eq(
            'issuer_one' => %w[2025-12-01 2025-11-01 2025-10-01],
          )
        end
      end
    end
  end

  describe '.monthly_dates_since' do
    it 'returns monthly dates from last month back through start_date' do
      travel_to Date.new(2026, 3, 15) do
        expect(described_class.monthly_dates_since(Date.new(2026, 1, 1))).to eq(
          %w[2026-02-01 2026-01-01],
        )
      end
    end

    it 'excludes last month before the turnover day' do
      travel_to Date.new(2026, 3, 3) do
        expect(described_class.monthly_dates_since(Date.new(2026, 1, 1))).to eq(
          %w[2026-01-01],
        )
      end
    end

    it 'includes last month on the turnover day' do
      travel_to Date.new(2026, 3, 4) do
        expect(described_class.monthly_dates_since(Date.new(2026, 1, 1))).to eq(
          %w[2026-02-01 2026-01-01],
        )
      end
    end

    it 'returns an empty array when start_date is after the current month' do
      travel_to Date.new(2026, 3, 15) do
        expect(described_class.monthly_dates_since(Date.new(2026, 4, 1))).to eq([])
      end
    end
  end

  describe '#unwrap' do
    let(:analytic) { Analytic.new(date: '2025-12-01', config: sp) }
    let(:report_hash) { { 'data' => { 'count_newly_created_accounts' => 42 } } }
    let(:storage_mock) { instance_double(AnalyticsReportStorage) }

    before do
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
    end

    it 'unwraps double-nested arrays' do
      allow(storage_mock).to receive(:fetch).and_return([[report_hash]])
      subject = described_class.new(analytic)
      expect(subject.data).to eq('count_newly_created_accounts' => 42)
    end

    it 'unwraps single-nested arrays' do
      allow(storage_mock).to receive(:fetch).and_return([report_hash])
      subject = described_class.new(analytic)
      expect(subject.data).to eq('count_newly_created_accounts' => 42)
    end

    it 'handles a flat hash' do
      allow(storage_mock).to receive(:fetch).and_return(report_hash)
      subject = described_class.new(analytic)
      expect(subject.data).to eq('count_newly_created_accounts' => 42)
    end

    it 'handles nil gracefully' do
      allow(storage_mock).to receive(:fetch).and_return(nil)
      subject = described_class.new(analytic)
      expect(subject.has_raw_data?).to be false
    end
  end

  describe '#has_raw_data?' do
    it 'returns true when report data is present' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'data' => { 'count_stayed_blocked' => 1 } }]],
      )
      expect(described_class.new(analytic).has_raw_data?).to be true
    end

    it 'returns false when no report data is found' do
      analytic = Analytic.new(date: '2025-10-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-10-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(nil)
      expect(described_class.new(analytic).has_raw_data?).to be false
    end
  end

  describe '#service_provider_name' do
    it 'returns the service provider name' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'provider_information' => { 'service_provider_name' => sp.friendly_name } }]],
      )
      expect(described_class.new(analytic).service_provider_name).to eq(sp.friendly_name)
    end
  end

  describe '#report_information_present?' do
    it 'returns false when the report does not have header info' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'report_information' => nil }]],
      )
      expect(described_class.new(analytic).report_information_present?).to be_falsey
    end

    it 'returns true when the report has header info' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'report_information' => { period_calendar_id: 20251201 } }]],
      )
      expect(described_class.new(analytic).report_information_present?).to be_truthy
    end
  end

  describe '#formatted_period_start_date' do
    it 'returns the period start date in proper format' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'report_information' => { 'period_start_date' => '2025-12-01 00:00:00 UTC' } }]],
      )
      expect(described_class.new(analytic).formatted_period_start_date).to eq('2025-12-01')
    end
  end

  describe '#period_calendar_id' do
    it 'returns the calendar ID for the selected period' do
      analytic = Analytic.new(date: '2025-12-01', config: sp)
      storage_mock = instance_double(AnalyticsReportStorage)
      allow(AnalyticsReportStorage).to receive(:new)
        .with(sp.issuer, '2025-12-01')
        .and_return(storage_mock)
      allow(storage_mock).to receive(:fetch).and_return(
        [[{ 'report_information' => { 'period_calendar_id' => 20251201 } }]],
      )
      expect(described_class.new(analytic).period_calendar_id).to eq(20251201)
    end
  end
end
