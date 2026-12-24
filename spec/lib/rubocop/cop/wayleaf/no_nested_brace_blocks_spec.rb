require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/no_nested_brace_blocks"

RSpec.describe RuboCop::Cop::Wayleaf::NoNestedBraceBlocks, :config do
  it "flags the nested check that pictures_finished? used to make" do
    expect_offense(<<~RUBY)
      planned_pictures.all? { |planned| pictures.any? { |picture| picture.position == planned["position"] && picture.finished? } }
                                                      ^ Don't put a `{ }` block inside another `{ }` block. Name what the inner block builds in a small method, then compare the collections.
    RUBY
  end

  it "flags a nested block written with numbered or it parameters" do
    expect_offense(<<~RUBY)
      keys.all? { pack_sections.any? { it.key == _1 } }
                                     ^ Don't put a `{ }` block inside another `{ }` block. Name what the inner block builds in a small method, then compare the collections.
    RUBY
  end

  it "accepts the named collections compared with set difference" do
    expect_no_offenses(<<~RUBY)
      planned? && (planned_positions - finished_picture_positions).empty?
      pictures.select(&:finished?).map(&:position)
    RUBY
  end

  it "accepts a symbol shorthand inside a brace block" do
    expect_no_offenses(<<~RUBY)
      books.map { |book| book.chapters.map(&:title) }
    RUBY
  end

  it "accepts a lambda inside a brace block" do
    expect_no_offenses(<<~RUBY)
      jobs.each { |job| retry_later(-> { job.perform }) }
    RUBY
  end

  it "accepts a brace block inside a do block" do
    expect_no_offenses(<<~RUBY)
      groups.each do |group|
        group.chapters.select { |chapter| chapter.ready? }
      end
    RUBY
  end
end
