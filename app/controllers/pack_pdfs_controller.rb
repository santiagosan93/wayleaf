class PackPdfsController < ApplicationController
  include PackScoped

  before_action :set_ready_pack

  def show
    content = Packs::Content.new(@reading_group, @pack).build
    result = Packs::Pdf.render(content, Current.grown_up.paper_size)
    send_data result.data, filename: content.filename, type: "application/pdf", disposition: "attachment"
  rescue Packs::Pdf::UnreadablePicture => error
    redirect_to reading_group_chapter_pack_path(@reading_group, @chapter), alert: "Picture #{error.number} couldn't be read, so no PDF was made. Leave it out and download again.", status: :see_other
  end
end
