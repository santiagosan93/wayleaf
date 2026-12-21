require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/env_boolean"

RSpec.describe RuboCop::Cop::Wayleaf::EnvBoolean, :config do
  it "flags comparing an env var with 1" do
    expect_offense(<<~RUBY)
      ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "1"
                                                   ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "flags comparing an env var read with brackets with 0" do
    expect_offense(<<~RUBY)
      "0" != ENV["FEATURE"]
      ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "flags 1 or 0 as a default" do
    expect_offense(<<~RUBY)
      ENV.fetch("FEATURE", "0")
                           ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "flags 1 or 0 as a block default" do
    expect_offense(<<~RUBY)
      ENV.fetch("FEATURE") { "1" }
                             ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
      ENV.fetch("FEATURE") { "0" }
                             ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "flags 1 or 0 as a fallback after ||" do
    expect_offense(<<~RUBY)
      ENV.fetch("FEATURE") || "1"
                              ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
      ENV["FEATURE"] || "0"
                        ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
      ENV.fetch("FEATURE", nil) || "1"
                                   ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "flags comparing with === in either order" do
    expect_offense(<<~RUBY)
      "1" === ENV.fetch("FEATURE", "false")
      ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
      ENV["FEATURE"] === "0"
                         ^^^ Use "true" or "false" for on/off environment variables, not "1" or "0".
    RUBY
  end

  it "accepts a true or false switch" do
    expect_no_offenses(<<~RUBY)
      ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "true"
    RUBY
  end

  it "accepts numbers that are not switches" do
    expect_no_offenses(<<~RUBY)
      ENV.fetch("RAILS_MAX_THREADS", 3)
      ENV.fetch("PORT", "3000")
      ENV.fetch("FEATURE", 1)
      ENV.fetch("FEATURE", 0)
      ENV.fetch("FEATURE") { 1 }
      ENV.fetch("FEATURE") || 3
      ENV.fetch("FEATURE") || "3000"
      ENV.fetch("FEATURE") { "3000" }
    RUBY
  end
end
