class GrownUpBook < ApplicationRecord
  belongs_to :grown_up
  belongs_to :book
  has_many :reading_groups, -> { order(:created_at) }, dependent: :destroy, inverse_of: :grown_up_book

  validates :book_id, uniqueness: { scope: :grown_up_id }

  def remove!
    transaction do
      next :already_removed unless self.class.lock.exists?(id)

      book.with_lock do
        destroy!
        book.discard_if_unused!
      end

      :removed
    end
  end

  def add_reading_group(attributes)
    group = reading_groups.build(attributes)
    group.creation_token = Digest::SHA256.hexdigest([ group.creation_token, *group.slice(*ReadingGroup::CHOSEN_ON_CREATE).values ].to_json) if group.creation_token.present?

    with_lock do
      sent_before = reading_groups.find_by(creation_token: group.creation_token)
      next sent_before if sent_before

      group.save
      group
    end
  end
end
