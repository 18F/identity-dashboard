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

  # @return [Boolean] whether this issuer publishes weekly reports at all
  def self.weekly_reports?(issuer)
    new(issuer).weekly_reports?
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
  #
  # No per-week existence check: `backend.fetch` already yields '{}' for a missing key, so
  # probing first would only add a round trip to every week that does have data. The folder
  # gate below is the check that matters, since it is what spares the issuers that publish
  # no weekly reports at all.
  def fetch_week
    return {} unless weekly_reports?

    JSON.parse(backend.fetch(weekly_key))
  end

  # Most issuers have no weekly folder yet, so this is the gate that decides whether weekly
  # reports are worth asking for at all. Cached per issuer because the answer is the same for
  # every week in a month.
  #
  # @return [Boolean] whether this issuer has a weekly report folder
  def weekly_reports?
    return false if issuer_id.blank?

    Rails.cache.fetch(weekly_folder_cache_key, expires_in: 1.hour) do
      backend.folder_exist?(weekly_folder)
    end
  end

  def all_issuers
    issuer_to_id_map.keys
  end

  private

  def build_key(qualifier, date)
    "#{qualifier}/monthly/#{date}.json"
  end

  # Weekly report objects are named for the whole week they cover, not for a single day:
  # '4388/weekly/2026-06-22_2026-06-28.json'. Refer to https://docs.google.com/document/d/1uirhBRR7piGyexU6ubKZiKi5u1ISTLQvR5AsTNLWKJ8
  def build_weekly_key(qualifier, date)
    week = Date.parse(date.to_s)
    span = "#{week.beginning_of_week.strftime('%F')}_#{week.end_of_week.strftime('%F')}"
    "#{qualifier}/weekly/#{span}.json"
  end

  def issuer_id
    issuer_to_id_map[issuer]
  end

  def weekly_folder
    "#{REPORT_VERSION}/#{issuer_id}/weekly"
  end

  def weekly_folder_cache_key
    "analytics_weekly_folder_exists/#{issuer_id}"
  end

  def weekly_key
    "#{REPORT_VERSION}/#{build_weekly_key(issuer_id, date)}"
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
