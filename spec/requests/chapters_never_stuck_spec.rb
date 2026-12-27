require "rails_helper"

RSpec.describe "A chapter list always leaves something to do", type: :request do
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, title: "Five chapters", gutenberg_id: 55, chapter_titles: %w[ One Two Three Four Five ]) }
  let(:without_play) { ActivitySection.keys - [ "play" ] }
  let!(:mia) { add_group("Bedtime with Mia") }
  let!(:leo) { add_group("Saturdays with Leo", sections: without_play) }

  before { get "/auth/google_oauth2/callback" }

  def add_group(name, sections: ActivitySection.keys)
    alex.shelve!(book).reading_groups.create!(name: name, age_range: "4_5", sections: sections)
  end

  def chapter(number)
    book.chapters.find_by!(position: number)
  end

  def click(number, group: mia)
    post reading_group_chapter_pack_path(group, chapter(number))
  end

  def tick(section, on, group: mia)
    patch reading_group_section_path(group, section), params: { on: on }
  end

  def all_but_play(number)
    pack = stored_pack(chapter(number), sections: without_play)
    pack.stop_working!
    pack
  end

  def stopped_before_play(*numbers)
    numbers.each { |number| all_but_play(number) }

    @fake_ai.on_ask { |name| raise Ai::OutOfCredit.new("no credit", model: "writing") if name.end_with?("_play") }
    numbers.each { |number| click(number) }
    drain_jobs
  end

  def lacking_a_picture(number)
    pack = all_but_play(number)
    pack.pictures.first.update!(status: :pending)
    pack
  end

  def expect_everywhere(group, labels)
    expect(offered(group)).to eq(labels)
    expect(caught_up(group)).to eq(labels)
    expect(labels.each_index.map { |index| Packs::Status.of(group, chapter(index + 1)) == :locked }).to eq(labels.map { |label| label == "Locked" })
  end

  describe "after an outage stops chapters 1 and 2 with Play unwritten" do
    before { stopped_before_play(1, 2) }

    it "opens nothing for the group that asked for Play" do
      expect_everywhere(mia, [ "Make pack", "Make pack", "Locked", "Locked", "Locked" ])
      expect(ChapterPack.made).to be_empty
    end

    it "opens the next two once the grown-up unticks Play" do
      tick("play", false)

      expect_everywhere(mia, [ "Ready", "Ready", "Make pack", "Make pack", "Locked" ])
      expect { click(3) }.to have_enqueued_job(MakePackJob).once
    end

    it "opens the next two, live, for a group that never had Play" do
      expect(sent_live(leo)).to eq("chapter_#{chapter(1).id}" => "Ready", "chapter_#{chapter(2).id}" => "Ready", "chapter_#{chapter(3).id}" => "Make pack", "chapter_#{chapter(4).id}" => "Make pack")
      expect_everywhere(leo, [ "Ready", "Ready", "Make pack", "Make pack", "Locked" ])
      expect(sent_live(mia).values_at("chapter_#{chapter(3).id}", "chapter_#{chapter(4).id}").compact).to all(eq("Locked"))
    end
  end

  describe "after packs finished without being marked as made" do
    before do
      [ 1, 2 ].each { |number| stored_pack(chapter(number)).stop_working! }
    end

    it "opens the next two" do
      expect_everywhere(mia, [ "Ready", "Ready", "Make pack", "Make pack", "Locked" ])
      expect { click(4) }.to have_enqueued_job(MakePackJob).once
    end

    it "never locks them again, and keeps the next two open, when another section is asked for and stops" do
      ChapterPack.destroy_all
      [ 1, 2 ].each { |number| all_but_play(number) }
      expect_everywhere(mia, [ "Make pack" ] * 4 + [ "Locked" ])

      stopped_before_play(2)

      expect(pack_for(chapter(2))).to be_out_of_service
      expect_everywhere(mia, [ "Make pack" ] * 4 + [ "Locked" ])
    end
  end

  describe "ticking a section that chapters 1 and 2 lack, after they opened 3 and 4" do
    before do
      stopped_before_play(1, 2)
      tick("play", false)
    end

    it "locks 3 and 4 again when neither was started" do
      tick("play", true)

      expect_everywhere(mia, [ "Make pack", "Make pack", "Locked", "Locked", "Locked" ])
      expect { click(3) }.not_to change(ChapterPack, :count)
    end

    describe "and 3 is being made" do
      let!(:third) { lacking_a_picture(3) }

      before do
        click(3)
        tick("play", true)
        ActionCable.server.pubsub.clear
      end

      it "lets 3 keep its place, so one of 1 and 2 waits" do
        expect_everywhere(mia, [ "Make pack", "Locked", "Make pack", "Locked", "Locked" ])
        expect { click(2) }.not_to change { enqueued_jobs.size }
      end

      it "opens 2 live once 3 is made, and never locks 3" do
        drain_jobs

        expect(third.reload).to be_made
        expect(sent_live(mia)).to eq("chapter_#{chapter(2).id}" => "Make pack", "chapter_#{chapter(3).id}" => "Make pack")
        expect_everywhere(mia, [ "Make pack", "Make pack", "Make pack", "Locked", "Locked" ])
      end

      it "opens 2 live if 3 stops instead, and keeps what 3 has" do
        @fake_ai.on_ask { |name| raise Ai::OutOfCredit.new("no credit", model: "image") if name == "image" }

        drain_jobs

        expect(sent_live(mia)).to include("chapter_#{chapter(2).id}" => "Make pack", "chapter_#{chapter(3).id}" => "Locked")
        expect_everywhere(mia, [ "Make pack", "Make pack", "Locked", "Locked", "Locked" ])
        expect(third.pack_sections.written.count).to eq(without_play.size)
      end
    end

    it "locks 2, live, for a group with Play when a group without it starts 3" do
      tick("play", true)
      lacking_a_picture(3)
      ActionCable.server.pubsub.clear
      click(3, group: leo)

      Packs::Broadcast.call(pack_for(chapter(3)))

      expect(sent_live(mia)).to include("chapter_#{chapter(2).id}" => "Locked", "chapter_#{chapter(3).id}" => "Make pack")
      expect(sent_live(leo)).to eq("chapter_#{chapter(3).id}" => "Making")
      expect_everywhere(mia, [ "Make pack", "Locked", "Make pack", "Locked", "Locked" ])
      expect_everywhere(leo, [ "Ready", "Ready", "Making", "Make pack", "Locked" ])
    end
  end
end
