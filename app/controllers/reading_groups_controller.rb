class ReadingGroupsController < ApplicationController
  before_action :set_grown_up_book, only: %i[ new create ]
  before_action :require_approved_book, only: %i[ new create ]
  before_action :set_reading_group, only: %i[ show edit update destroy ]

  def show
    @chapters = @reading_group.book.chapters
  end

  def new
    @reading_group = @grown_up_book.reading_groups.build
  end

  def create
    @reading_group = @grown_up_book.reading_groups.build(reading_group_params)
    if @reading_group.save
      redirect_to @reading_group, notice: "#{@reading_group.name} is ready. Here are the chapters."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @reading_group.update(reading_group_params)
      redirect_to @reading_group, notice: ("Saved." if params[:reading_group].key?(:name)), status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    grown_up_book = @reading_group.grown_up_book
    @reading_group.destroy!
    redirect_to grown_up_book, notice: "#{@reading_group.name} is removed.", status: :see_other
  end

  private

    def set_grown_up_book
      @grown_up_book = Current.grown_up.grown_up_books.find(params[:grown_up_book_id])
    end

    def require_approved_book
      redirect_to book_chapters_path(@grown_up_book.book) unless @grown_up_book.book.chapters_approved?
    end

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.find(params[:id])
    end

    def reading_group_params
      params.expect(reading_group: [ :name, :age_range, :score_mode, sections: [] ])
    end
end
