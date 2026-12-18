require 'rails_helper'

describe Report::IdV do
  let(:mock_reports) do
    mock = instance_double(Reports)
    allow(mock).to receive(:data).and_return(test_data)
    mock
  end

  subject { described_class.new(mock_reports) }

  describe 'with valid data' do
    let(:test_data) do
      JSON.parse(Rails.root.join(
        'spec/fixtures/reports/v2/4388/monthly/2025-12-01.json',
      ).read)['data']
    end

    it 'returns a #proofing_success_chart' do
      expect(subject.proofing_success_chart).to eq({
        type: :pie_chart,
        data: [
          ['Pass', 91.4],
          ['Not Pass', 8.6],
        ],
        options: {
          title: 'Proofing Success Rate',
          donut: true,
          suffix: '%',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'Percentage of users who were successfully redirected to the application ' \
                'during this window',
            },
            caption: {
              useHTML: true,
              text: 'Percentage of users who successfully completed identity verification ' \
                'credentials out of total users attempting, controlling for fraud and ' \
                'abandonment.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Proofing Success Rate</h2>',
              },
            },
            chart: { colorCount: 4, styledMode: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: true,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end

    it 'returns a #access_path_chart' do
      expect(subject.access_path_chart).to eq({
        type: :bar_chart,
        data: [
          { name: 'Dead End', data: [['', 7.41]] },
          { name: 'Path Forward', data: [['', 92.59]] },
        ],
        options: {
          title: 'Path to Access Rate',
          stacked: true,
          max: 100,
          suffix: '%',
          style_class: 'data-graph__color-swapped',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'Percentage of users who attempted verification, how many had a way forward ' \
                'during this window',
            },
            caption: {
              useHTML: true,
              text: 'This is counting 1 - (users who dead-ended / users who attempted). It ' \
                'shows, out of all users who attempted, who weren\'t dead-ended.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Path to Access Rate</h2>',
              },
            },
            chart: { colorCount: 4, styledMode: true },
            legend: { reversed: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: false,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end

    it 'returns a #channels_chart' do
      expect(subject.channels_chart).to eq({
        type: :pie_chart,
        data: [
          ['Remote Unattended', 81.33],
          ['Preverified', 2.67],
          ['In-Person Proofing', 4.0],
          ['Physical Letter', 12.0],
        ],
        options: {
          title: 'Identity Verification Channels',
          donut: true,
          suffix: '%',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'How users verified their identity during this window',
            },
            caption: {
              useHTML: true,
              text: 'Channels through which users verified their identity credentials.<br/>
<b>• Preverified</b>: A user created a verification profile (passed proofing) elsewhere prior ' \
'to this window.<br/>
<b>• Remote Unattended</b>: Users who went through the online proofing process.<br/>
<b>• In-Person Proofing</b>: users who completed their proofing process through in person ' \
'verification.<br/>
<b>• Physical Letter</b>: users who completed their address verification through receiving a ' \
'letter from the Post Office.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Identity Verification Channels</h2>',
              },
            },
            chart: { colorCount: 4, styledMode: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: true,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end

    it 'returns a #friction_chart' do
      expect(subject.friction_chart).to eq({
        type: :bar_chart,
        data: [
          ['Document Upload UX', 3],
          ['Proofing and Handoff Finalization Issue', 2],
          ['Selfie UX Issue', 1],
          ['Identity Resolution Attribute Mismatch', 2],
          ['Phone Number Record Check Failure', 1],
          ['Temporary Technical Issue', nil],
        ],
        options: {
          title: 'Points of User Friction',
          style_class: 'data-graph__color-reduced',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'Where users experienced the most difficulty completing verification ' \
                'during this window',
            },
            caption: {
              useHTML: true,
              text: 'Counts represent users who hit given friction points across document ' \
                'authentication, identity resolution, and address verification steps and did ' \
                'not get past the block in the reporting window.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Points of User Friction</h2>',
              },
            },
            chart: { colorCount: 2, styledMode: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: true,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end
  end

  describe 'with zeroed data' do
    let(:test_data) do
      {
        'pct_proofing_success' => 0,
        'pct_path_to_access' => 0,
        'count_pass_online_finalization' => 0,
        'count_skip_preverified_finalization' => 0,
        'count_pass_ipp' => 0,
        'count_pass_via_letter' => 0,
        'count_blocked_document_upload_ux' => 0,
        'count_proofing_handoff_friction' => 0,
        'count_selfie_ux' => 0,
        'count_identity_resolution_attribute_mismatch' => 0,
        'count_phone_number_record_check_failure' => 0,
        'count_temporary_technical_issues' => 0,
        # A valid key that does not count toward IdV data
        'count_auth_successful' => rand(0..100),
      }
    end

    it 'returns empty data in the #proofing_success_chart' do
      expect(subject.proofing_success_chart[:data]).to eq([])
    end

    it 'returns empty data in the #access_path_chart' do
      expect(subject.access_path_chart[:data]).to eq([])
    end

    it 'returns a #channels_chart' do
      expect(subject.channels_chart).to eq({
        type: :pie_chart,
        data: [
          ['Remote Unattended', nil],
          ['Preverified', nil],
          ['In-Person Proofing', nil],
          ['Physical Letter', nil],
        ],
        options: {
          title: 'Identity Verification Channels',
          donut: true,
          suffix: '%',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'How users verified their identity during this window',
            },
            caption: {
              useHTML: true,
              text: 'Channels through which users verified their identity credentials.<br/>
<b>• Preverified</b>: A user created a verification profile (passed proofing) elsewhere prior ' \
'to this window.<br/>
<b>• Remote Unattended</b>: Users who went through the online proofing process.<br/>
<b>• In-Person Proofing</b>: users who completed their proofing process through in person ' \
'verification.<br/>
<b>• Physical Letter</b>: users who completed their address verification through receiving a ' \
'letter from the Post Office.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Identity Verification Channels</h2>',
              },
            },
            chart: { colorCount: 4, styledMode: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: true,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end

    it 'returns a #friction_chart' do
      expect(subject.friction_chart).to eq({
        type: :bar_chart,
        data: [
          ['Document Upload UX', nil],
          ['Proofing and Handoff Finalization Issue', nil],
          ['Selfie UX Issue', nil],
          ['Identity Resolution Attribute Mismatch', nil],
          ['Phone Number Record Check Failure', nil],
          ['Temporary Technical Issue', nil],
        ],
        options: {
          title: 'Points of User Friction',
          style_class: 'data-graph__color-reduced',
          library: {
            title: { align: 'left' },
            subtitle: {
              align: 'left',
              text: 'Where users experienced the most difficulty completing verification ' \
                'during this window',
            },
            caption: {
              useHTML: true,
              text: 'Counts represent users who hit given friction points across document ' \
                'authentication, identity resolution, and address verification steps and did ' \
                'not get past the block in the reporting window.',
            },
            accessibility: {
              screenReaderSection: {
                beforeChartFormat: '<h2>Points of User Friction</h2>',
              },
            },
            chart: { colorCount: 2, styledMode: true },
            plotOptions: {
              series: {
                animation: false,
                colorByPoint: true,
              },
            },
            yAxis: {
              gridLineColor: '#888',
              minTickInterval: 1,
            },
          },
        },
      })
    end
  end

  describe 'with nil data' do
    let(:test_data) do
      {
        'pct_proofing_success' => nil,
        'pct_path_to_access' => nil,
        'count_pass_online_finalization' => nil,
        'count_skip_preverified_finalization' => nil,
        'count_pass_ipp' => nil,
        'count_pass_via_letter' => nil,
        'count_blocked_document_upload_ux' => nil,
        'count_proofing_handoff_friction' => nil,
        'count_selfie_ux' => nil,
        'count_identity_resolution_attribute_mismatch' => nil,
        'count_phone_number_record_check_failure' => nil,
        'count_temporary_technical_issue' => nil,
        # A valid key that does not count toward IdV data
        'count_auth_successful' => rand(0..100),
      }
    end

    it 'returns empty data in the #proofing_success_chart' do
      expect(subject.proofing_success_chart[:data]).to eq([])
    end

    it 'returns empty data in the #access_path_chart' do
      expect(subject.access_path_chart[:data]).to eq([])
    end

    it 'returns empty data in the #channels_chart' do
      expect(subject.channels_chart[:data]).to eq([])
    end

    it 'returns empty data in the #friction_chart' do
      expect(subject.friction_chart[:data]).to eq([])
    end
  end
end
