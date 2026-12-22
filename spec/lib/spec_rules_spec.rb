require "rails_helper"

RSpec.describe "Spec rules" do
  it "starts threads only through concurrently, so every race spec runs the same way" do
    threads = Rails.root.glob("spec/**/*_spec.rb").select { |file| file.read.match?(/\bThread\.new\b/) && file.basename.to_s != "spec_rules_spec.rb" }

    expect(threads.map { |file| file.relative_path_from(Rails.root).to_s }).to be_empty
  end
end
