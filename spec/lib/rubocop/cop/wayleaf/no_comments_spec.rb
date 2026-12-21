require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/no_comments"

RSpec.describe RuboCop::Cop::Wayleaf::NoComments, :config do
  it "flags a comment on its own line" do
    expect_offense(<<~RUBY)
      # Finds the grown-up
      ^^^^^^^^^^^^^^^^^^^^ Remove this comment. If it truly has to stay, start it with `# exception:` and say why.
      find_grown_up
    RUBY
  end

  it "flags a comment at the end of a line" do
    expect_offense(<<~RUBY)
      find_grown_up # by uid
                    ^^^^^^^^ Remove this comment. If it truly has to stay, start it with `# exception:` and say why.
    RUBY
  end

  it "flags an exception marker with no reason" do
    expect_offense(<<~RUBY)
      # exception:
      ^^^^^^^^^^^^ Remove this comment. If it truly has to stay, start it with `# exception:` and say why.
      find_grown_up
    RUBY
  end

  it "accepts a comment that starts with an exception and a reason" do
    expect_no_offenses(<<~RUBY)
      # exception: Google requires this exact scope string
      find_grown_up
    RUBY
  end

  it "accepts string interpolation that looks like a comment" do
    expect_no_offenses(<<~'RUBY')
      prompt = <<~TEXT
        #{style}
      TEXT
    RUBY
  end
end
