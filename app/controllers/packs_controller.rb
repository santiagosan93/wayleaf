class PacksController < ApplicationController
  include PackScoped

  before_action :set_ready_pack, only: :show

  def show
    preview = Packs::Preview.new(@reading_group, @pack)
    @cards = preview.cards
    @sections = preview.chosen_sections
    @empty_sections = preview.sections_left_empty
    @needing_some_picture = preview.needing_some_picture
    content = preview.content.build
    @has_activities = content.sections.any?
    @guide_pages = Packs::Pdf.guide_pages(content, Current.grown_up.paper_size)
  end

  def create
    case Packs::Request.call(@reading_group, @chapter)
    when :unavailable
      redirect_to @reading_group, alert: "#{@chapter.title} can't be made.", status: :see_other
    when :locked
      redirect_to @reading_group, alert: "#{@chapter.title} is locked. It opens as earlier packs are made.", status: :see_other
    when :removed
      group_gone
    else
      redirect_to @reading_group, status: :see_other
    end
  end
end
