require 'rails_helper'

class MockAnalytic
  attr_writer :cadence

  def initialize(data)
    @data = data
  end

  def config
    MockAnalytic.new(@data)
  end

  def issuer
    @data['issuer']
  end

  def date
    @data['report_information']['period_start_date']
  end

  def date_valid?
    /\d{4}-\d{2}-\d{2}/.match? date
  end

  def cadence
    @cadence || :monthly
  end

  def weekly?
    cadence == :weekly
  end
end

def mock_report_identity(file_name, cadence: :monthly)
  test_data = JSON.parse(File.read(file_name))
  analytic = MockAnalytic.new(test_data)
  analytic.cadence = cadence

  Reports.new(analytic)
end

describe AnalyticsReportCsv do
  let(:may_report) do
    mock_report_identity(
      'spec/fixtures/reports/v2/4388/monthly/2026-05-01.json',
    )
  end
  let(:june_report) do
    mock_report_identity(
      'spec/fixtures/reports/v2/4388/monthly/2026-06-01.json',
    )
  end
  let(:july_report) do
    mock_report_identity(
      'spec/fixtures/reports/v2/4388/monthly/2026-07-01.json',
    )
  end
  # The weeks overlapping July 2026. The first starts in June, which is the boundary case we
  # care about: it still gets a column and still carries its full seven days of data.
  let(:july_weekly_reports) do
    %w[
      2026-06-29_2026-07-05
      2026-07-06_2026-07-12
      2026-07-13_2026-07-19
      2026-07-20_2026-07-26
      2026-07-27_2026-08-02
    ].map do |week_span|
      mock_report_identity(
        "spec/fixtures/reports/v2/4388/weekly/#{week_span}.json",
        cadence: :weekly,
      )
    end
  end

  let(:subject) { described_class.new(july_report, june_report, may_report) }

  before do
    Rails.cache.delete('analytics_issuer_to_id_map')
    Rails.cache.delete('analytics_weekly_folder_exists/4388')
  end

  describe '#report_data_csv' do
    let(:exported_csv) { subject.report_data_csv }

    it 'outputs expected data' do
      csv = CSV.parse(exported_csv)
      expect(csv.length).to eq(46)
      expect(csv[0]).to eq(['', 'Category', 'Description',
                            'Requested Month', 'Prior Month', 'Two Months Prior'])

      expect(csv[1]).to eq(['Start Date', '', 'First day of the reporting period',
                            '2026-07-01', '2026-06-01', '2026-05-01'])
      expect(csv[2]).to eq(
        [
          'Number of Users Who Accessed Your Services',
          'Usage',
          'Total number of users that accessed services via Login.gov',
          '73679', '62232', '51881'
        ],
      )
      expect(csv[6]).to eq(
        [
          'Identity Verified Users',
          'Identity Verification',
          'Total number of identity verified users (new and preverified)',
          '73679', '62232', '51881'
        ],
      )
      expect(csv[27]).to eq(
        [
          'Proofing and Handoff Finalization Issue',
          'Identity Verification',
          'Number of attempts where the user was unable to complete identity verification due ' \
            'to an issue on the final step',
          '889', '704', '612'
        ],
      )
      expect(csv[30][0]).to eq('Phone Number Record Check Failure')
      expect(csv[30][3]).to eq('2155')
      expect(csv[40]).to eq(
        ['SMS', 'Authentication', 'Proportion of successful authentications using SMS',
         '0.3777', '0.3826', '0.3788'],
      )
    end

    context 'with weekly reports' do
      let(:subject) do
        described_class.new(july_report, june_report, may_report, weekly: july_weekly_reports)
      end

      it 'appends a numbered column for every week overlapping the month' do
        csv = CSV.parse(exported_csv)

        expect(csv[0]).to eq(['', 'Category', 'Description',
                              'Requested Month', 'Prior Month', 'Two Months Prior',
                              'Week 1', 'Week 2', 'Week 3', 'Week 4', 'Week 5'])
      end

      it 'uses each week start date for the Start Date row' do
        csv = CSV.parse(exported_csv)

        expect(csv[1]).to eq(['Start Date', '', 'First day of the reporting period',
                              '2026-07-01', '2026-06-01', '2026-05-01',
                              '2026-06-29', '2026-07-06', '2026-07-13',
                              '2026-07-20', '2026-07-27'])
      end

      it 'reports a full week of data for a week that only partly falls in the month' do
        csv = CSV.parse(exported_csv)

        # Week 1 starts 2026-06-29, so only July 1st-5th fall inside the requested month.
        # The column still carries all seven days.
        expect(csv[2]).to eq(
          [
            'Number of Users Who Accessed Your Services', 'Usage',
            'Total number of users that accessed services via Login.gov',
            '73679', '62232', '51881',
            '12525', '16209', '15473', '13999', '16946'
          ],
        )
      end

      it 'keeps the row count unchanged' do
        expect(CSV.parse(exported_csv).length).to eq(46)
      end

      context 'when fewer than three months are passed in' do
        let(:subject) { described_class.new(july_report, weekly: july_weekly_reports) }

        it 'pads the missing month columns so the weeks stay under their headers' do
          csv = CSV.parse(exported_csv)

          expect(csv[0]).to eq(['', 'Category', 'Description',
                                'Requested Month', 'Prior Month', 'Two Months Prior',
                                'Week 1', 'Week 2', 'Week 3', 'Week 4', 'Week 5'])
          expect(csv[1]).to eq(['Start Date', '', 'First day of the reporting period',
                                '2026-07-01', '', '',
                                '2026-06-29', '2026-07-06', '2026-07-13',
                                '2026-07-20', '2026-07-27'])
        end

        it 'pads the missing month columns in the data rows too' do
          csv = CSV.parse(exported_csv)

          expect(csv[2]).to eq(
            [
              'Number of Users Who Accessed Your Services', 'Usage',
              'Total number of users that accessed services via Login.gov',
              '73679', '', '',
              '12525', '16209', '15473', '13999', '16946'
            ],
          )
        end
      end
    end

    context 'when no week has any data' do
      let(:empty_weeks) do
        Array.new(5) { Reports.new(Analytic.new(cadence: :weekly)) }
      end
      let(:subject) do
        described_class.new(july_report, june_report, may_report, weekly: empty_weeks)
      end

      it 'omits the weekly columns entirely' do
        csv = CSV.parse(exported_csv)

        expect(csv[0]).to eq(['', 'Category', 'Description',
                              'Requested Month', 'Prior Month', 'Two Months Prior'])
        expect(csv[1]).to eq(['Start Date', '', 'First day of the reporting period',
                              '2026-07-01', '2026-06-01', '2026-05-01'])
      end
    end

    context 'when a metric has no description' do
      before do
        I18n.backend.eager_load!
        I18n.backend.store_translations(:en,
reports: { descriptions: { count_active_users: nil } })
      end

      after { I18n.reload! }

      it 'leaves the description blank' do
        csv = CSV.parse(exported_csv)
        expect(csv[2]).to eq(['Number of Users Who Accessed Your Services', 'Usage', '',
                              '73679', '62232', '51881'])
      end
    end

    it 'only outputs headers with blank data' do
      blank_report = Reports.new(Analytic.new)
      blank_subject = described_class.new(blank_report)
      csv = CSV.parse(blank_subject.report_data_csv)
      expect(csv.length).to be(1)
      expect(csv[0]).to eq(['', 'Category', 'Description',
                            'Requested Month', 'Prior Month', 'Two Months Prior'])
    end

    context 'when one month is passed in' do
      let(:subject) { described_class.new(july_report) }

      it 'only outputs data for that month' do
        csv = CSV.parse(exported_csv)
        expect(csv.length).to eq(46)
        # This currently does not change the headers. We could, but I'm skipping it for now for
        # YAGNI reasons
        expect(csv[1]).to eq(['Start Date', '', 'First day of the reporting period', '2026-07-01'])
        expect(csv[6]).to eq(
          [
            'Identity Verified Users',
            'Identity Verification',
            'Total number of identity verified users (new and preverified)',
            '73679',
          ],
        )
      end
    end
  end

  describe '#filename' do
    it 'provides a filename based on report contents' do
      expect(subject.filename).to eq('logingov_dol_lost_and_found_database_20260701.csv')
    end
  end
end
