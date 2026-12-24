source "https://rubygems.org"

ruby file: ".ruby-version"

gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "tailwindcss-rails"
gem "jbuilder"
gem "haml-rails"

gem "tzinfo-data", platforms: %i[ windows jruby ]

gem "solid_queue"
gem "solid_cable"

gem "bootsnap", require: false

gem "thruster", require: false

gem "prawn", "~> 2.5"

gem "image_processing", "~> 2.0"
gem "ruby-vips", require: false
gem "aws-sdk-s3", require: false
gem "rubyzip", "~> 3.0"

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  gem "bundler-audit", require: false

  gem "rspec-rails"

  gem "brakeman", require: false

  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"

  gem "capybara", require: false
  gem "selenium-webdriver", require: false
end

gem "dotenv", "~> 3.2", groups: [ :development, :test ]

gem "omniauth", "~> 2.4"
gem "omniauth-google-oauth2", "~> 1.2"
gem "omniauth-rails_csrf_protection", "~> 2.0"

gem "anthropic", "~> 2.12"

gem "webmock", ">= 6.0", group: :test

gem "pdf-reader", "~> 2.16", group: :test
