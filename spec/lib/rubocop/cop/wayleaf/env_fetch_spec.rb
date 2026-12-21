require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/env_fetch"

RSpec.describe RuboCop::Cop::Wayleaf::EnvFetch, :config do
  it "flags reading with brackets" do
    expect_offense(<<~RUBY)
      client_id = ENV["GOOGLE_CLIENT_ID"]
                  ^^^^^^^^^^^^^^^^^^^^^^^ Read environment variables with `ENV.fetch("NAME", default)`, not `ENV["NAME"]`.
    RUBY
  end

  it "flags reading with brackets inside a condition" do
    expect_offense(<<~RUBY)
      pidfile ENV.fetch("PIDFILE", nil) if ENV["PIDFILE"]
                                           ^^^^^^^^^^^^^^ Read environment variables with `ENV.fetch("NAME", default)`, not `ENV["NAME"]`.
    RUBY
  end

  it "flags calling a method on a bracket read" do
    expect_offense(<<~RUBY)
      ENV["CI"].present?
      ^^^^^^^^^ Read environment variables with `ENV.fetch("NAME", default)`, not `ENV["NAME"]`.
    RUBY
  end

  it "accepts ENV.fetch with a default" do
    expect_no_offenses(<<~RUBY)
      ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "true"
    RUBY
  end

  it "accepts setting a variable" do
    expect_no_offenses(<<~RUBY)
      ENV["BUNDLE_GEMFILE"] ||= "Gemfile"
      ENV["RAILS_ENV"] = "test"
    RUBY
  end
end
