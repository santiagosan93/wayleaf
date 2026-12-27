require "rails_helper"

RSpec.describe GrownUp do
  def auth(uid:, email:, name:)
    OmniAuth::AuthHash.new(uid: uid, info: { email: email, name: name })
  end

  describe ".from_omniauth" do
    it "creates a grown-up once and refreshes email and name on the next sign-in" do
      first = described_class.from_omniauth(auth(uid: "u1", email: "old@example.com", name: "Old Name"))

      second = nil
      expect {
        second = described_class.from_omniauth(auth(uid: "u1", email: "new@example.com", name: "New Name"))
      }.not_to change(described_class, :count)

      expect(second.id).to eq(first.id)
      expect(second.reload.email).to eq("new@example.com")
      expect(second.name).to eq("New Name")
    end

    it "defaults paper size to a4" do
      expect(described_class.from_omniauth(auth(uid: "u2", email: "a@example.com", name: "A"))).to be_a4
    end
  end

  describe "#initials" do
    it "comes from the name" do
      expect(described_class.new(name: "Alex Rivera", email: "x@example.com").initials).to eq("AR")
    end
  end

  describe "#owner?" do
    it "is true for the owner's email, ignoring case and spaces around it" do
      expect(described_class.new(email: " #{described_class::OWNER_EMAIL.upcase} ")).to be_owner
    end

    it "is false for anyone else" do
      expect(described_class.new(email: "alex@example.com")).not_to be_owner
      expect(described_class.new(email: "x#{described_class::OWNER_EMAIL}")).not_to be_owner
      expect(described_class.new(email: nil)).not_to be_owner
    end
  end
end
