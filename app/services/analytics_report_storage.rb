# Defines fetching reports from AWS S3 Buckets on production and local disk in development/test
#
# This class abstracts away having to map between the issuer string and the
# issuer/service_provider ID. You should give this class the issuer string, and it will try to find
# a mapping file to look up the corresponding IDs.
# It will then use the IDs to tell the backend (S3 or Disk) which filename to fetch.
class AnalyticsReportStorage
  REPORT_VERSION = 'v2'.freeze
  attr_reader :backend, :issuer, :date

  def self.fetch(issuer, date)
    new(issuer, date).fetch
  end

  # Fetches weekly report data when it exists for the issuer and date.
  # @return [Hash] parsed report data, or an empty hash when no weekly report is available
  def self.fetch_week(issuer, date)
    new(issuer, date).fetch_week
  end

  def self.use_s3?
    S3.default_config[:bucket] && S3.default_config[:prefix]
  end

  def initialize(issuer = nil, date = nil)
    (@issuer, @date) = issuer, date
    @backend = if self.class.use_s3?
                 AnalyticsReportStorage::S3.new
               else
                 AnalyticsReportStorage::Disk.new
               end
  end

  def fetch
    JSON.parse(backend.fetch("#{REPORT_VERSION}/#{build_key(issuer_to_id_map[issuer], date)}"))
  end

  # @return [Hash] parsed weekly report data, or an empty hash when none is available
  def fetch_week
    return {} unless week_available?

    JSON.parse(backend.fetch(weekly_key))
  end

  # @return [Boolean] whether a weekly report exists for this issuer and date
  def week_available?
    issuer_to_id_map[issuer].present? && backend.exist?(weekly_key)
  end

  def time_interval
    build_key(issuer, date).split('/')[1]
  end

  def all_issuers
    issuer_to_id_map.keys
  end

  private

  def build_key(qualifier, date)
    "#{qualifier}/monthly/#{date}.json"
  end

  def build_weekly_key(qualifier, date)
    "#{qualifier}/weekly/#{date}.json"
  end

  def weekly_key
    "#{REPORT_VERSION}/#{build_weekly_key(issuer_to_id_map[issuer], date)}"
  end

  def fetch_id_map
    backend.fetch 'issuers_service_provider_id.json'
  end

  def issuer_to_id_map
    @issuer_to_id_map ||= Rails.cache.fetch('analytics_issuer_to_id_map', expires_in: 1.hour) do
      mapping_data = JSON.parse(fetch_id_map)
      if mapping_data.present?
        mapping_data.transform_values { |v| v['id'] }
      else
        {}
      end
    end
  end
end
