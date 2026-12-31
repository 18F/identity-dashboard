require 'rails_helper'

RSpec.describe AnalyticsReportStorage do
  before { Rails.cache.clear }

  let(:test_issuer) { 'test:issuer' }
  let(:test_date) { '2025-12-01' }

  describe 'local disk storage' do
    let(:storage_root) { Rails.root.join('tmp/test_analytics_reports') }

    before(:all) do
      # Clear the cache once before starting this entire block of tests
      # since the tests use a different storage location
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end

    before do
      FileUtils.mkdir_p(storage_root)
      allow(IdentityConfig.store).to receive(:local_reports_folder).and_return(storage_root)
    end

    after do
      FileUtils.rm_rf(storage_root)
      # Also clear the cache after each test in this block
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end

    describe '#fetch' do
      it 'returns parsed JSON content' do
        mock_data_location = File.join(file_fixture_path, '..', 'reports')
        allow(IdentityConfig.store).to receive(:local_reports_folder).and_return(
          mock_data_location,
        )

        real_issuer = 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test'
        result = described_class.fetch(real_issuer, test_date)

        expect(result['issuer']).to eq(real_issuer)
        expect(result['data'].keys.count).to eq(62)
      end

      it 'returns an empty result for a  non-existent file' do
        expect(described_class.fetch('fake', test_date)).to eq({})
      end
    end

    describe '#fetch_week' do
      let(:real_issuer) { 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test' }
      let(:weekly_report) { { 'issuer' => real_issuer, 'data' => { 'a_key' => 1 } } }
      let(:weekly_folder) do
        File.join(storage_root, described_class::REPORT_VERSION, '4388', 'weekly')
      end
      # Weekly reports are named for the whole Monday-through-Sunday week they cover.
      # test_date is the Monday that starts this span.
      let(:test_week_span) { '2025-12-01_2025-12-07' }

      before do
        FileUtils.cp(
          File.join(file_fixture_path, '..', 'reports', 'issuers_service_provider_id.json'),
          storage_root,
        )
      end

      it 'returns parsed JSON when a weekly report exists' do
        FileUtils.mkdir_p(weekly_folder)
        File.write(File.join(weekly_folder, "#{test_week_span}.json"), weekly_report.to_json)

        expect(described_class.fetch_week(real_issuer, test_date)).to eq(weekly_report)
      end

      it 'asks for the key the warehouse actually writes, spanning the full week' do
        storage = described_class.new(real_issuer, test_date)
        FileUtils.mkdir_p(weekly_folder)
        allow(storage.backend).to receive(:fetch).and_call_original

        storage.fetch_week

        expect(storage.backend).to have_received(:fetch)
          .with("#{described_class::REPORT_VERSION}/4388/weekly/#{test_week_span}.json")
      end

      it 'resolves any day of the week to the report for that week' do
        FileUtils.mkdir_p(weekly_folder)
        File.write(File.join(weekly_folder, "#{test_week_span}.json"), weekly_report.to_json)

        # A Thursday inside the week starting on test_date
        expect(described_class.fetch_week(real_issuer, '2025-12-04')).to eq(weekly_report)
      end

      it 'returns an empty result when the weekly folder is missing' do
        expect(described_class.fetch_week(real_issuer, test_date)).to eq({})
      end

      it 'returns an empty result when the weekly folder lacks the requested date' do
        weekly_folder = File.join(storage_root, described_class::REPORT_VERSION, '4388', 'weekly')
        FileUtils.mkdir_p(weekly_folder)
        File.write(File.join(weekly_folder, '2024-01-01_2024-01-07.json'), weekly_report.to_json)

        expect(described_class.fetch_week(real_issuer, test_date)).to eq({})
      end

      it 'does not query storage at all when the weekly folder is missing' do
        storage = described_class.new(real_issuer, test_date)
        # Warm the id map before setting the expectation, since that also uses #fetch
        storage.weekly_reports?
        expect(storage.backend).to_not receive(:fetch)

        expect(storage.fetch_week).to eq({})
      end

      it 'returns an empty result for an unmapped issuer without touching storage' do
        storage = described_class.new('fake', test_date)
        expect(storage.backend).to_not receive(:folder_exist?)

        expect(storage.fetch_week).to eq({})
      end
    end

    describe '#weekly_reports?' do
      let(:real_issuer) { 'urn:gov:gsa:openidconnect.profiles:sp:sso:dol_test' }
      let(:weekly_folder) do
        File.join(storage_root, described_class::REPORT_VERSION, '4388', 'weekly')
      end

      before do
        FileUtils.cp(
          File.join(file_fixture_path, '..', 'reports', 'issuers_service_provider_id.json'),
          storage_root,
        )
      end

      it 'is true when the issuer has a weekly folder' do
        FileUtils.mkdir_p(weekly_folder)

        expect(described_class.weekly_reports?(real_issuer)).to be(true)
      end

      it 'is true even when the folder holds no report for the current month' do
        FileUtils.mkdir_p(weekly_folder)
        File.write(File.join(weekly_folder, '2024-01-01_2024-01-07.json'), '{}')

        expect(described_class.weekly_reports?(real_issuer)).to be(true)
      end

      it 'is false when the issuer has no weekly folder' do
        expect(described_class.weekly_reports?(real_issuer)).to be(false)
      end

      it 'is false for an unmapped issuer' do
        expect(described_class.weekly_reports?('fake')).to be(false)
      end

      it 'checks the folder once per issuer across instances' do
        # The CSV export asks once per week in the month, so an uncached check would mean
        # five or six identical lookups per export.
        FileUtils.mkdir_p(weekly_folder)
        mock_backend = instance_double(AnalyticsReportStorage::Disk)
        allow(mock_backend).to receive(:fetch).with('issuers_service_provider_id.json')
          .and_return(%({"#{real_issuer}": {"id": 4388}}))
        allow(mock_backend).to receive(:folder_exist?).and_return(true)
        allow(AnalyticsReportStorage::Disk).to receive(:new).and_return(mock_backend)
        Rails.cache.delete 'analytics_issuer_to_id_map'

        3.times { described_class.weekly_reports?(real_issuer) }

        expect(mock_backend).to have_received(:folder_exist?).once
      end

      it 'caches per issuer rather than globally' do
        mock_backend = instance_double(AnalyticsReportStorage::Disk)
        allow(mock_backend).to receive(:fetch).with('issuers_service_provider_id.json')
          .and_return(%({"#{real_issuer}": {"id": 4388}, "other:issuer": {"id": 1939}}))
        allow(mock_backend).to receive(:folder_exist?)
          .with("#{described_class::REPORT_VERSION}/4388/weekly").and_return(true)
        allow(mock_backend).to receive(:folder_exist?)
          .with("#{described_class::REPORT_VERSION}/1939/weekly").and_return(false)
        allow(AnalyticsReportStorage::Disk).to receive(:new).and_return(mock_backend)
        Rails.cache.delete 'analytics_issuer_to_id_map'

        expect(described_class.weekly_reports?(real_issuer)).to be(true)
        expect(described_class.weekly_reports?('other:issuer')).to be(false)
      end
    end
  end

  describe 'S3 storage' do
    let(:s3_client_with_stubs) { Aws::S3::Client.new(stub_responses: true) }
    let(:bucket_name) { 'test-reports-bucket' }
    let(:bucket_prefix) { 'int/portal' }

    before(:all) do
      # Clear the cache once before starting this entire block of tests
      # since the tests use a different storage location
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end

    before do
      allow(IdentityConfig.store).to receive_messages(
        aws_reports_bucket: bucket_name,
        aws_reports_path: bucket_prefix,
      )
      s3_client_with_stubs.stub_responses(:get_object, body: File.read(
        File.join(file_fixture_path, '..', 'reports', 'issuers_service_provider_id.json'),
      ))
      allow(Aws::S3::Client).to receive(:new).and_return(s3_client_with_stubs)
    end

    after do
      # Also clear the cache after each test in this block

      Rails.cache.delete 'analytics_issuer_to_id_map'
    end

    describe '#fetch' do
      context 'via S3' do
        let(:report_data) { [{ 'a_json_key' => 'a_json_value' }] }
        let(:s3_body) { double(read: report_data.to_json) }
        let(:test_issuer_id) { rand(1..1000) }
        let(:expected_s3_key) { "#{test_issuer_id}/monthly/#{test_date}.json" }

        before do
          allow(s3_client_with_stubs).to receive(:list_objects_v2).with(
            bucket: 'test-reports-bucket', prefix: 'int/portal/',
          ).and_return(double(
            contents: [
              double(key: 'issuers_service_provider_id.json'),
              double(key: expected_s3_key),
            ],
          ))
          allow(s3_client_with_stubs).to receive(:get_object).with(any_args) do |args|
            flunk(['Unexpected arguments', args])
          end
          allow(s3_client_with_stubs).to receive(:get_object)
            .with(bucket: bucket_name, key: 'int/portal/issuers_service_provider_id.json')
            .and_return(double(body: double(
              read: <<~JSON,
                {"#{test_issuer}": {"id": #{test_issuer_id}}}
              JSON
            )))
          allow(s3_client_with_stubs).to receive(:get_object)
            .with(bucket: bucket_name, key: "int/portal/v2/#{expected_s3_key}")
            .and_return(double(body: s3_body))
        end

        it 'returns parsed JSON from S3' do
          result = described_class.fetch(test_issuer, test_date)

          expect(result).to eq(report_data)
        end

        it 'calls S3 only once with correct bucket and key' do
          described_class.fetch(test_issuer, test_date)

          expect(s3_client_with_stubs).to have_received(:get_object)
            .with(bucket: bucket_name, key: "int/portal/v2/#{expected_s3_key}")
            .once
        end
      end
    end
  end

  describe '#issuer_to_id_map caching' do
    it 'fetches the mapping file once across multiple instances' do
      mock_backend = instance_double(AnalyticsReportStorage::Disk)
      allow(AnalyticsReportStorage::S3).to receive(:default_config).and_return({})
      allow(AnalyticsReportStorage::Disk).to receive(:new).and_return(mock_backend)
      # Clear the cache to ensure the new value of `fetch_id_map` gets used
      Rails.cache.delete 'analytics_issuer_to_id_map'
      allow(mock_backend).to receive(:fetch).with('issuers_service_provider_id.json')
        .and_return(%({"#{test_issuer}": {"id": 123}}))

      Rails.cache.clear
      described_class.new.all_issuers
      described_class.new.all_issuers

      expect(mock_backend).to have_received(:fetch).once

      # Since we populated the cache with `fetch_id_map`, we now have to clear the cache
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end
  end

  describe '#all_issuers' do
    it 'returns a list when mapping data is present' do
      expect(AnalyticsReportStorage::S3).to receive(:default_config).and_return({})
      mock_backend = instance_double(AnalyticsReportStorage::Disk)
      expect(AnalyticsReportStorage::Disk).to receive(:new).and_return(mock_backend)
      expect(mock_backend).to receive(:fetch).with('issuers_service_provider_id.json')
        .and_return(%({"#{test_issuer}": {"id": 123}}))
      # Clear the cache to ensure the new value of `fetch_id_map` gets used
      Rails.cache.delete 'analytics_issuer_to_id_map'

      expect(described_class.new.all_issuers).to eq([test_issuer])

      # Since we populated the cache with `fetch_id_map`, we now have to clear the cache
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end

    it 'returns an empty list when the mapping data is missing' do
      expect(AnalyticsReportStorage::S3).to receive(:default_config).and_return({})
      mock_backend = instance_double(AnalyticsReportStorage::Disk)
      expect(AnalyticsReportStorage::Disk).to receive(:new).and_return(mock_backend)
      expect(mock_backend).to receive(:fetch).with('issuers_service_provider_id.json')
        .and_return('[]')
      expect(described_class.new.all_issuers).to eq([])

      # Since this populates the mapping cache with the blank data, we now have to clear the cache
      Rails.cache.delete 'analytics_issuer_to_id_map'
    end
  end
end
