require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/avoid_tap"

RSpec.describe RuboCop::Cop::Wayleaf::AvoidTap, :config do
  it "flags tap with a block" do
    expect_offense(<<~RUBY)
      find_or_initialize_by(uid: 1).tap do |record|
                                    ^^^ Assign the object to a local variable and work on it instead of using `tap`.
        record.save!
      end
    RUBY
  end

  it "flags tap with a block argument" do
    expect_offense(<<~RUBY)
      record.tap(&:save!)
             ^^^ Assign the object to a local variable and work on it instead of using `tap`.
    RUBY
  end

  it "flags tap called with safe navigation" do
    expect_offense(<<~RUBY)
      record&.tap(&:save!)
              ^^^ Assign the object to a local variable and work on it instead of using `tap`.
    RUBY
  end

  it "accepts assigning to a local variable" do
    expect_no_offenses(<<~RUBY)
      record = find_or_initialize_by(uid: 1)
      record.save!
      record
    RUBY
  end
end
