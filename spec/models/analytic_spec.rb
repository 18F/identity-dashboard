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

  describe '#cadence' do
    it 'defaults to monthly so the common case needs no argument' do
      expect(analytic.cadence).to eq(:monthly)
      expect(analytic.weekly?).to be(false)
    end

    it 'can be set to weekly' do
      analytic.cadence = :weekly

      expect(analytic.cadence).to eq(:weekly)
      expect(analytic.weekly?).to be(true)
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

      it 'stays monthly' do
        expect(analytic.months_ago(1).weekly?).to be(false)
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

  describe '#weeks_in_month' do
    # Each context below overrides this. July 2026 is the useful default: it starts on a
    # Wednesday and ends on a Friday, so both boundary weeks hang outside the month.
    let(:date) { '2026-07-01' }

    before do
      analytic.config = valid_service_provider
      analytic.date = date
    end

    def week_dates(subject)
      subject.weeks_in_month.map { |week| week.date.strftime('%F') }
    end

    context 'when the month starts and ends mid-week' do
      let(:date) { '2026-07-01' }

      it 'includes the weeks that only partly overlap the month' do
        # 2026-07-01 is a Wednesday, so Week 1 starts in June.
        # 2026-07-31 is a Friday, so Week 5 ends in August.
        expect(week_dates(analytic)).to eq(
          %w[2026-06-29 2026-07-06 2026-07-13 2026-07-20 2026-07-27],
        )
      end
    end

    context 'when the month starts on a Monday' do
      let(:date) { '2025-12-01' }

      it 'starts the first week on the first of the month' do
        expect(week_dates(analytic)).to eq(
          %w[2025-12-01 2025-12-08 2025-12-15 2025-12-22 2025-12-29],
        )
      end
    end

    context 'when the month starts on a Sunday' do
      let(:date) { '2026-03-01' }

      it 'includes the week starting the previous month and spans six weeks' do
        # The worst case for a Monday-based week: a 31-day month starting on a Sunday
        # overlaps six distinct weeks.
        expect(week_dates(analytic)).to eq(
          %w[2026-02-23 2026-03-02 2026-03-09 2026-03-16 2026-03-23 2026-03-30],
        )
      end
    end

    context 'when the month is February in a leap year' do
      let(:date) { '2024-02-01' }

      it 'includes every overlapping week' do
        expect(week_dates(analytic)).to eq(
          %w[2024-01-29 2024-02-05 2024-02-12 2024-02-19 2024-02-26],
        )
      end
    end

    context 'when any day of the month is given' do
      let(:date) { '2026-07-17' }

      it 'uses the weeks of the containing month' do
        expect(week_dates(analytic)).to eq(
          %w[2026-06-29 2026-07-06 2026-07-13 2026-07-20 2026-07-27],
        )
      end
    end

    context 'when the date is invalid' do
      let(:date) { [nil, rand(1..10_000).to_s].sample }

      it 'returns an empty list rather than guessing a month' do
        expect(analytic.weeks_in_month).to eq([])
      end
    end

    it 'retains the config on every week' do
      expect(analytic.weeks_in_month.map(&:config).uniq).to eq([valid_service_provider])
    end

    it 'marks every week as weekly so the caller cannot mismatch the cadence' do
      expect(analytic.weeks_in_month).to all(be_weekly)
    end

    it 'never includes a week with no day inside the month' do
      month = Date.parse(date)

      analytic.weeks_in_month.each do |week|
        days = (week.date..(week.date + 6.days))
        expect(days.any? { |day| day.month == month.month && day.year == month.year }).to be(true)
      end
    end
  end
end
