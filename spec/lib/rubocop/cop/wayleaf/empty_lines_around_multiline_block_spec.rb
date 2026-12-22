require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/empty_lines_around_multiline_block"

RSpec.describe RuboCop::Cop::Wayleaf::EmptyLinesAroundMultilineBlock, :config do
  it "flags a missing empty line before the block" do
    expect_offense(<<~RUBY)
      def run
        prepare
        items.each do |item|
        ^^^^^^^^^^^^^^^^^^^^ Add an empty line before a multi-line `do ... end` block.
          item.save!
        end

        finish
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY
  end

  it "flags a missing empty line after the block" do
    expect_offense(<<~RUBY)
      def run
        prepare

        items.each do |item|
          item.save!
        end
        ^^^ Add an empty line after a multi-line `do ... end` block.
        finish
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY
  end

  it "flags both sides at once" do
    expect_offense(<<~RUBY)
      def run
        prepare
        items.each do |item|
        ^^^^^^^^^^^^^^^^^^^^ Add an empty line before a multi-line `do ... end` block.
          item.save!
        end
        ^^^ Add an empty line after a multi-line `do ... end` block.
        finish
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY
  end

  it "adds a single empty line between two blocks" do
    expect_offense(<<~RUBY)
      def run
        prepare

        a.each do |x|
          x.save!
        end
        ^^^ Add an empty line after a multi-line `do ... end` block.
        b.each do |x|
          x.save!
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        a.each do |x|
          x.save!
        end

        b.each do |x|
          x.save!
        end
      end
    RUBY
  end

  it "flags an assignment with a block" do
    expect_offense(<<~RUBY)
      def run
        prepare
        result = Foo.transaction do
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Add an empty line before a multi-line `do ... end` block.
          work
        end
        ^^^ Add an empty line after a multi-line `do ... end` block.
        result
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        result = Foo.transaction do
          work
        end

        result
      end
    RUBY
  end

  it "does not flag the first or last statement of a body" do
    expect_no_offenses(<<~RUBY)
      def approve
        with_lock do
          work
        end
      end

      def other
        prepare

        with_lock do
          work
        end
      end
    RUBY
  end

  it "does not flag a one-line block" do
    expect_no_offenses(<<~RUBY)
      def run
        prepare
        items.each do |item| item.save! end
        finish
      end
    RUBY
  end

  it "does not flag a multi-line brace block" do
    expect_no_offenses(<<~RUBY)
      def run
        prepare
        items.each { |item|
          item.save!
        }
        finish
      end
    RUBY
  end

  it "puts the empty line above an exception comment" do
    expect_offense(<<~RUBY)
      def run
        prepare
        # exception: needed
        ^^^^^^^^^^^^^^^^^^^ Add an empty line before a multi-line `do ... end` block.
        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY

    expect_correction(<<~RUBY)
      def run
        prepare

        # exception: needed
        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY
  end

  it "accepts an empty line above an exception comment" do
    expect_no_offenses(<<~RUBY)
      def run
        prepare

        # exception: needed
        items.each do |item|
          item.save!
        end

        finish
      end
    RUBY
  end
end
