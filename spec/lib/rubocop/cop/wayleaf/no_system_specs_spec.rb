require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/no_system_specs"

RSpec.describe RuboCop::Cop::Wayleaf::NoSystemSpecs, :config do
  let(:message) { "System specs are banned: check the browser locally with the verify-wayleaf skill, and cover server behaviour with a request spec." }

  it "flags type: :system metadata on a group" do
    expect_offense(<<~RUBY, "spec/requests/signing_in_spec.rb")
      RSpec.describe "Signing in", type: :system do
                                   ^^^^^^^^^^^^^ #{message}
      end
    RUBY
  end

  it "flags type: :system metadata on an example" do
    expect_offense(<<~RUBY, "spec/requests/signing_in_spec.rb")
      it "clicks", js: true, type: :system do
                             ^^^^^^^^^^^^^ #{message}
      end
    RUBY
  end

  it "flags any file under spec/system" do
    source = parse_source("RSpec.describe \"Signing in\" do\nend\n", "spec/system/signing_in_spec.rb")
    offenses = _investigate(cop, source)

    expect(offenses.map(&:message)).to eq([ message ])
  end

  it "accepts other metadata" do
    expect_no_offenses(<<~RUBY, "spec/requests/signing_in_spec.rb")
      RSpec.describe "Signing in", type: :request do
      end
    RUBY
  end

  it "accepts a spec outside spec/system" do
    source = parse_source("RSpec.describe \"Signing in\" do\nend\n", "spec/requests/signing_in_spec.rb")

    expect(_investigate(cop, source)).to be_empty
  end
end
