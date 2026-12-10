class AnalyticsReportStorage
  # Pull analytics reports from S3
  # This class does not know about the mapping between the issuer string and the issuer ID,
  class S3
    attr_reader :service_config

    # can this be a constant?
    def self.default_config
      { bucket: IdentityConfig.store.aws_reports_bucket,
        prefix: IdentityConfig.store.aws_reports_path,
        region: IdentityConfig.store.aws_region }
    end

    def initialize(service_config = nil)
      @service_config = service_config || S3.default_config
    end

    # @param key [String] example: '1234/monthly/2026-04-01.json'
    def fetch(key)
      s3_client.get_object(
        bucket: service_config[:bucket],
        key: "#{service_config[:prefix]}/#{key}",
      ).body.read
    rescue Aws::S3::Errors::NoSuchKey
      '{}'
    end

    # S3 has no real folders, so "does the folder exist" means "is there at least one object
    # under this prefix". One object is enough, hence max_keys: 1.
    #
    # @param key [String] the object prefix. Example: 'v2/1234/weekly'
    # @return [Boolean] whether any object exists under that prefix
    def folder_exist?(key)
      s3_client.list_objects_v2(
        bucket: service_config[:bucket],
        prefix: "#{service_config[:prefix]}/#{key}/",
        max_keys: 1,
      ).key_count.positive?
    end

    private

    def s3_client
      @s3_client ||= Aws::S3::Client.new(region: service_config[:region])
    end
  end
end
