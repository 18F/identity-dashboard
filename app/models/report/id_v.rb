module Report
  # Partner reporting for Identity Validation data
  class IdV < Report::Base
    FRICTION_POINT_KEYS = %w[
      blocked_document_upload_ux
      proofing_handoff_friction
      selfie_ux
      identity_resolution_attribute_mismatch
      phone_number_record_check_failure
      temporary_technical_issues
    ].map { |key| "count_#{key}" }.freeze

    VERIFICATION_CHANNEL_KEYS = %w[
      pass_online_finalization
      skip_preverified_finalization
      pass_ipp
      pass_via_letter
    ].map { |key| "count_#{key}" }.freeze

    def proofing_success_chart
      {
        type: :pie_chart,
        data: proofing_success_data,
        options: merge_options({
          title: 'Proofing Success Rate',
          subtitle: 'Percentage of users who were successfully redirected to the application ' \
            'during this window',
          caption: 'Percentage of users who successfully completed identity verification ' \
            'credentials out of total users attempting, controlling for fraud and abandonment.',
          donut: true,
          suffix: '%',
        }),
      }
    end

    def access_path_chart
      {
        type: :bar_chart,
        data: access_path_data,
        options: merge_options({
          title: 'Path to Access Rate',
          subtitle: 'Percentage of users who attempted verification, how many had a way forward ' \
            'during this window',
          caption: 'This is counting 1 - (users who dead-ended / users who attempted). It ' \
            "shows, out of all users who attempted, who weren't dead-ended.",
          stacked: true,
          style_class: 'data-graph__color-swapped',
          max: 100,
          suffix: '%',
          library: {
            # For some reason, the legend in Highcharts for stacked horizontal bar charts defaults
            # to the opposite direction in which the bars are stacked.
            legend: { reversed: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: false,
              },
            },
          },
        }),
      }
    end

    def channels_chart
      {
        type: :pie_chart,
        data: channels_data,
        options: merge_options({
          title: 'Identity Verification Channels',
          subtitle: 'How users verified their identity during this window',
          caption: 'Channels through which users verified their identity credentials.<br/>
<b>• Preverified</b>: A user created a verification profile (passed proofing) elsewhere prior to ' \
'this window.<br/>
<b>• Remote Unattended</b>: Users who went through the online proofing process.<br/>
<b>• In-Person Proofing</b>: users who completed their proofing process through in person ' \
'verification.<br/>
<b>• Physical Letter</b>: users who completed their address verification through receiving a ' \
'letter from the Post Office.',
          donut: true,
          suffix: '%',
        }),
      }
    end

    def friction_chart
      {
        type: :bar_chart,
        data: friction_data,
        options: merge_options({
          title: 'Points of User Friction',
          style_class: 'data-graph__color-reduced',
          subtitle: 'Where users experienced the most difficulty completing verification during ' \
            'this window',
          caption: 'Counts represent users who hit given friction points across document ' \
            'authentication, identity resolution, and address verification steps and did not ' \
            'get past the block in the reporting window.',
          library: { chart: { colorCount: 2 } },
        }),
      }
    end

    private

    def proofing_success_data
      return [] unless data['pct_proofing_success'].present? &&
                       data['pct_proofing_success'].positive?

      [
        ['Pass', nil_if_zero(rounded_percentage(data['pct_proofing_success']))],
        ['Not Pass', nil_if_zero(rounded_percentage(1.0 - data['pct_proofing_success']))],
      ]
    end

    def access_path_data
      return [] unless data['pct_path_to_access'].present? &&
                       data['pct_path_to_access'].positive?

      [
        { name: 'Dead End',
          data: [['', nil_if_zero(rounded_percentage(1 - data['pct_path_to_access']))]] },
        { name: 'Path Forward',
          data: [['', rounded_percentage(data['pct_path_to_access'])]] },
      ]
    end

    def channels_data
      return [] unless data.values_at(*VERIFICATION_CHANNEL_KEYS).any?

      total = data.values_at(*VERIFICATION_CHANNEL_KEYS).filter { |val| val }.sum
      verification_channels = as_array_with_i18n_labels(
        VERIFICATION_CHANNEL_KEYS.select { |key| data.key?(key) },
      )
      # Turn integers into rounded percentages
      verification_channels.map do |(key, value)|
        [key, nil_if_zero(divide_and_round(value, total))]
      end
    end

    def friction_data
      return [] unless data.values_at(*FRICTION_POINT_KEYS).any?

      nil_zero_values(
        as_array_with_i18n_labels(FRICTION_POINT_KEYS.select { |key| data.key?(key) }),
      )
    end

    def divide_and_round(numerator, denominator)
      return 0 unless numerator && denominator.positive?

      rounded_percentage(numerator / denominator.to_f)
    end
  end
end
