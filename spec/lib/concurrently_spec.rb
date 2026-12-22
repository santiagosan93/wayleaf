require "rails_helper"

RSpec.describe Concurrently, "#concurrently", :concurrent do
  let!(:chapter) { create_book(uploader: create_grown_up, chapter_titles: %w[ A ]).chapters.first }

  def unlocked_increment
    lambda do
      read = Chapter.where(id: chapter.id).pick(:position)
      Chapter.where(id: chapter.id).update_all(position: read + 1)
    end
  end

  def leave_one_idle_connection
    pool = ActiveRecord::Base.connection_pool
    pool.disconnect!
    idle = pool.checkout
    idle.verify!
    pool.checkin(idle)
  end

  it "starts the blocks together when only one thread finds an open connection, so an unlocked read-then-write loses an update" do
    lost = Array.new(10).count do
      chapter.update_columns(position: 0)
      leave_one_idle_connection
      concurrently(unlocked_increment, unlocked_increment)
      chapter.reload.position < 2
    end

    expect(lost).to be >= 9
  end
end
