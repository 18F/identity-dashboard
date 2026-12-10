module Report
  # This class represents how we format data for inclusion in CSV files
  class CSV < Base
    def initialize(report_data)
      @report_data = report_data
      super
    end

    def column
      @column ||= labeled_keys.index_with do |key|
        { header: I18n.t("reports.#{key}"), category: category(key), description: description(key),
          data: data[key] }
      end
    end

    def data_for(key)
      return '' if column.blank? || column[key].blank?

      column[key][:data]
    end

    private

    def category(key)
      I18n.t("reports.categories.#{key}", default: '')
    end

    def description(key)
      I18n.t("reports.descriptions.#{key}", default: '')
    end
  end
end
