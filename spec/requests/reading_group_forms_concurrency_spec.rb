require "rails_helper"

RSpec.describe "Saving reading group forms from two tabs at the same time", :concurrent, type: :request do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, title: "Peter Pan", gutenberg_id: 16) }
  let!(:group) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }

  def save_sections(session, without:)
    lambda do
      session.patch "/reading_groups/#{group.id}", params: { reading_group: { sections: [ "" ] + ActivitySection.keys - [ without ] }, opened: { sections: [ "" ] + ActivitySection.keys } }
      session.response
    end
  end

  def save_edit_form(session, **typed)
    lambda do
      opened = { name: "Bedtime with Mia", age_range: "4_5", score_mode: "everyone" }
      session.patch "/reading_groups/#{group.id}", params: { reading_group: opened.merge(typed), opened: opened }
      session.response
    end
  end

  it "keeps both tabs' changes when edit forms opened together save different fields at once" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      group.update!(name: "Bedtime with Mia", age_range: "4_5", score_mode: "everyone")

      responses = concurrently(save_edit_form(first, name: "Bedtime with Mia and Leo"), save_edit_form(second, age_range: "8_10"))

      expect(responses.map(&:status)).to all(eq(303))
      expect(group.reload).to have_attributes(name: "Bedtime with Mia and Leo", age_range: "8_10")
    end
  end

  it "keeps both tabs' unticked sections when the no-JavaScript form is saved in both at once" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      group.update!(sections: ActivitySection.keys)

      responses = concurrently(save_sections(first, without: "making"), save_sections(second, without: "play"))

      expect(responses.map(&:status)).to all(eq(303))
      expect(group.reload.sections).to eq(ActivitySection.keys - %w[ making play ])
    end
  end
end
