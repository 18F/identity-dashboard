source 'https://rubygems.org'

ruby "~> #{File.read(File.join(__dir__, '.ruby-version')).strip}"

gem 'active_model_serializers', '>= 0.10.16'
gem 'acts_as_paranoid'
# pod identity requires 3.188.0
# https://docs.aws.amazon.com/eks/latest/userguide/pod-id-minimum-sdk.html
gem 'autoprefixer-rails', '~> 10.1'
gem 'aws-sdk-core', '>= 3.188.0'
gem 'aws-sdk-s3', '>= 1.208.0', require: false
# Official ActionMailer delivery method for SES. The gem also requires aws-sdk-sesv2.
gem 'aws-actionmailer-ses', '~> 1.2'
# 1.93 is the newest SES gem that still runs on the locked aws-sdk-core.
gem 'aws-sdk-ses', '~> 1.93.0', require: false
# 1.92 is the newest SES v2 gem that still runs on the locked aws-sdk-core.
gem 'aws-sdk-sesv2', '~> 1.92.0', require: false
gem 'browser'
gem 'bundler'
gem 'chartkick', '~> 5.2'
gem 'colorize'
gem 'connection_pool'
gem 'cssbundling-rails'
gem 'csv'
gem 'devise', '~> 5.0.4'
gem 'dotenv-rails', '~> 2.8', '>= 2.8.1'
gem 'enum_help'
gem 'faraday', '>= 2.14.3'
gem 'identity-hostdata', git: 'https://github.com/18F/identity-hostdata.git', tag: 'v4.4.2'
gem 'identity-logging', git: 'https://github.com/18f/identity-logging.git', tag: 'v0.1.0'
gem 'identity_validations', git: 'https://github.com/18f/identity-validations.git', tag: 'v0.9.1'
gem 'jsbundling-rails', '>= 1.2.2'
gem 'json-jwt', '>= 1.15.3'
gem 'jwt'
gem 'kaminari'
gem 'lru_redux'
gem 'minitar', '~> 1.1'
gem 'newrelic_rpm', '>= 6.14.0'
gem 'nokogiri', '~> 1.19.4'
gem 'omniauth_login_dot_gov', git: 'https://github.com/18f/omniauth_login_dot_gov.git',
                              branch: 'main'
gem 'omniauth-rails_csrf_protection', '>= 2.0.0'
gem 'paper_trail', '~>17'
gem 'pg'
gem 'propshaft'
gem 'pry-rails'
gem 'puma', '>= 8.0.4'
gem 'pundit', '>= 2.3.1'
gem 'rack-canonical-host', '>= 1.2.0'
gem 'rack-timeout', require: false
# If you update the rails version, please change the targeted
# version in .rubocop.yml
gem 'rack-attack', '~> 6.7'
gem 'rails', '~> 8.0.5'
gem 'redacted_struct'
gem 'redis', '>= 3.2.0'
gem 'responders', '~> 3.1', '>= 3.1.1'
gem 'rest-client', '~> 2.1'
gem 'rouge'
gem 'ruby_regex'
gem 'saml_idp', github: '18F/saml_idp', tag: 'v0.25.3-18f'
gem 'secure_headers', '>= 7.3.0'
gem 'simple_form', '~> 5.3', '>= 5.3.0'
gem 'uglifier'
gem 'view_component', '>= 4.9.0'
gem 'wicked', '~> 2.0'

group :development do
  gem 'better_errors'
  gem 'binding_of_caller'
  gem 'bummr', require: false
  gem 'listen', '~> 3.3'
  gem 'web-console', '>= 4.2.1'
end

group :development, :test do
  gem 'bullet', '>= 7.0.5'
  gem 'bundler-audit', '~> 0.9.3', require: false
  gem 'factory_bot_rails', '~> 6.3', '>= 6.3.0'
  gem 'i18n-tasks', '>= 1.0.13'
  gem 'pry-byebug'
  gem 'redcarpet', require: false # currently used for documentation only
  gem 'rspec_junit_formatter'
  gem 'rspec-rails', '~> 6.0', '>= 6.0.0'
  gem 'rubocop', '~> 1.75.0', require: false
  gem 'rubocop-capybara', require: false
  gem 'rubocop-factory_bot', require: false
  gem 'rubocop-performance', require: false
  gem 'rubocop-rails', '>= 2.9', require: false
  gem 'rubocop-rspec', require: false
  gem 'rubocop-rspec_rails', require: false
  gem 'yard', '>= 0.9.44', require: false
end

group :test do
  gem 'axe-core-rspec', '~> 4.2'
  gem 'capybara', git: 'https://github.com/teamcapybara/capybara.git',
                  branch: 'master',
                  ref: '2171fc39b83c8711bd7d9db84785e729f4c5f466'
  gem 'fakefs', require: 'fakefs/safe'
  gem 'rack_session_access'
  gem 'rails-controller-testing', '>= 1.0.5'
  gem 'selenium-webdriver'
  gem 'shoulda-matchers'
  gem 'simplecov', '~> 0.22.0'
  gem 'simplecov-cobertura'
  gem 'sinatra', '~> 4.2.2'
  gem 'timecop'
  gem 'webmock'
  gem 'websocket-driver', '>= 0.9.1'
end

group :production do
  gem 'rails_serve_static_assets'
end
