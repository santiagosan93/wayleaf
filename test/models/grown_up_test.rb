require "test_helper"

class GrownUpTest < ActiveSupport::TestCase
  def auth(uid:, email:, name:)
    OmniAuth::AuthHash.new(uid: uid, info: { email: email, name: name })
  end

  test "from_omniauth creates a grown-up once and refreshes email and name on the next sign-in" do
    first = GrownUp.from_omniauth(auth(uid: "u1", email: "old@example.com", name: "Old Name"))

    assert_no_difference "GrownUp.count" do
      @second = GrownUp.from_omniauth(auth(uid: "u1", email: "new@example.com", name: "New Name"))
    end

    assert_equal first.id, @second.id
    assert_equal "new@example.com", @second.reload.email
    assert_equal "New Name", @second.name
  end

  test "paper size defaults to a4" do
    assert GrownUp.from_omniauth(auth(uid: "u2", email: "a@example.com", name: "A")).a4?
  end

  test "initials come from the name" do
    assert_equal "AR", GrownUp.new(name: "Alex Rivera", email: "x@example.com").initials
  end
end
