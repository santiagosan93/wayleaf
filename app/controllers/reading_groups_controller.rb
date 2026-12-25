class ReadingGroupsController < ApplicationController
  before_action :set_grown_up_book, only: %i[ new create ]
  before_action :require_approved_book, only: %i[ new create ]
  before_action :set_reading_group, only: %i[ show edit update destroy ]

  def show
    @chapters = @reading_group.book.chapters.to_a
    @states = Packs::Status.for(@reading_group, @chapters)
    @steps = Packs::Steps.current(@chapters.select { |chapter| @states[chapter.id] == :making }, @reading_group.age_range)
    @outage_reasons = Packs::Status.outage_reasons(@chapters.select { |chapter| @states[chapter.id] == :out_of_service }, @reading_group.age_range)
  end

  def new
    @reading_group = @grown_up_book.reading_groups.build
  end

  def create
    @reading_group = @grown_up_book.add_reading_group(reading_group_params)
    if @reading_group.persisted?
      redirect_to @reading_group, notice: "#{@reading_group.name} is ready. Here are the chapters."
    else
      render :new, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotFound
    book_gone
  end

  def edit
  end

  def update
    case @reading_group.revise(reading_group_params, opened: opened_params)
    when :saved
      redirect_to @reading_group, notice: "Saved.", status: :see_other
    when :invalid
      render :edit, status: :unprocessable_entity
    when :clashed
      flash.now[:alert] = "This group was changed somewhere else while you were editing, so nothing was saved. The form now shows that change, with yours still typed in. Save again to keep yours."
      render :edit, status: :conflict
    when :removed
      group_gone
    end
  end

  def destroy
    case @reading_group.remove!
    when :removed
      redirect_to grown_up_book_path(@reading_group.grown_up_book_id), notice: "#{@reading_group.name} is removed.", status: :see_other
    when :already_removed
      group_gone
    end
  end

  private

    def set_grown_up_book
      @grown_up_book = Current.grown_up.grown_up_books.eager_load(:book).find_by(id: params[:grown_up_book_id])
      book_gone unless @grown_up_book
    end

    def require_approved_book
      redirect_to book_chapters_path(@grown_up_book.book) unless @grown_up_book.book.chapters_approved?
    end

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.eager_load(:grown_up_book, :book).find_by(id: params[:id])
      group_gone unless @reading_group
    end

    def reading_group_params
      params.expect(reading_group: [ :name, :age_range, :score_mode, :creation_token, sections: [] ])
    end

    def opened_params
      params.fetch(:opened, {}).permit(:name, :age_range, :score_mode, sections: []).to_h
    end
end
