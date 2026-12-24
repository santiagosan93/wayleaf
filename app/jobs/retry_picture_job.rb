class RetryPictureJob < ApplicationJob
  discard_on ActiveRecord::RecordNotFound

  def perform(picture_id, token)
    Packs::RetryPicture.call(Picture.find(picture_id), token)
  ensure
    picture = Picture.find_by(id: picture_id)
    Packs::Broadcast.picture(picture) if picture
  end
end
