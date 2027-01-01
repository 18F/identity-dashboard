require 'rails_helper'

describe UserSession do
  describe '#call' do
    context 'when the user exists with an email not ending in an allowlisted tld' do
      it 'returns the user' do
        user = create(:user, email: 'test@test.com')
        auth_hash = {
          'email' => 'test@test.com',
          'all_emails' => ['test@test.com', 'another@example.com'],
          'uuid' => '123-asdf-qwerty',
        }
        subject = described_class.new(auth_hash).call

        expect(subject).to eq(user)
        expect(subject.uuid).to eq('123-asdf-qwerty')
      end
    end

    context 'when the user exists and has email ending with an allowlisted tld' do
      it 'returns the user' do
        user = create(:user, email: 'test@test.agency.gov')
        auth_hash = {
          'email' => 'test@test.agency.gov',
          'all_emails' => ['test@test.agency.gov', 'another@example.com'],
          'uuid' => '123-asdf-qwerty',
        }
        subject = described_class.new(auth_hash).call

        expect(subject).to eq(user)
        expect(subject.email).to eq('test@test.agency.gov')
        expect(subject.uuid).to eq('123-asdf-qwerty')
      end
    end

    context 'when the user signs in with non-registered email' do
      it 'returns the user if the registered email is associated with their LG account' do
        user = create(:user, email: 'test@agency.gov')
        auth_hash = {
          'email' => 'test@test.com',
          'all_emails' => ['test@test.com', 'test@agency.gov'],
          'uuid' => '123-asdf-qwerty',
        }
        subject = described_class.new(auth_hash).call

        expect(subject).to eq(user)
        expect(subject.uuid).to eq('123-asdf-qwerty')
      end
    end

    context 'when more than one email on the LG account is registered in the Portal' do
      it 'returns the user registered with the email the partner signed in with' do
        # Sorts and is created first, so the database returns it first for the other emails
        create(:user, email: 'personal@example.com')
        gov_user = create(:user, email: 'test@agency.gov')
        auth_hash = {
          'email' => 'test@agency.gov',
          'all_emails' => ['personal@example.com', 'test@agency.gov'],
          'uuid' => '123-asdf-qwerty',
        }
        subject = described_class.new(auth_hash).call

        expect(subject).to eq(gov_user)
        expect(subject.uuid).to eq('123-asdf-qwerty')
      end
    end

    context 'when the user does not exist and does not have a allowlisted email' do
      it 'returns nil' do
        auth_hash = {
          'email' => 'test@bad.email',
          'all_emails' => ['test@bad.email', 'another@example.com'],
        }
        subject = described_class.new(auth_hash).call
        expect(subject).to eq(nil)
      end
    end

    context 'when the user does not exist and does have an allowlisted email' do
      it 'creates and returns the user' do
        auth_hash = {
          'email' => 'test@gsa.gov',
          'all_emails' => ['test@gsa.gov', 'another@example.com'],
        }
        subject = described_class.new(auth_hash).call
        user = User.find_by(email: 'test@gsa.gov')

        expect(subject).to eq(user)
        expect(subject.email).to eq('test@gsa.gov')
      end
    end

    context 'in a prod_like_env' do
      before do
        allow(IdentityConfig.store).to receive_messages(prod_like_env: true)
      end

      it 'does not create a user for a new user login even if they have an allowlisted tld' do
        auth_hash = {
          'email' => 'test@gsa.gov',
          'all_emails' => ['test@gsa.gov', 'another@example.com'],
        }
        subject = described_class.new(auth_hash).call
        user = User.find_by(email: 'test@gsa.gov')

        expect(user).to be_nil
        expect(subject).to eq(nil)
      end
    end
  end
end
