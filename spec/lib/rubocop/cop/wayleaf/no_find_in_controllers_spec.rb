require "rubocop"
require "rubocop/rspec/support"
require_relative "../../../../../lib/rubocop/cop/wayleaf/no_find_in_controllers"

RSpec.describe RuboCop::Cop::Wayleaf::NoFindInControllers, :config do
  it "flags find with an id" do
    expect_offense(<<~RUBY)
      @book = Current.grown_up.books.find(params[:book_id])
                                     ^^^^ `find` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`.
    RUBY
  end

  it "flags lookups that raise when nothing matches" do
    expect_offense(<<~RUBY)
      Book.find_by!(id: params[:id])
           ^^^^^^^^ `find_by!` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`.
      Book.where(id: params[:id]).sole
                                  ^^^^ `sole` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`.
      Book.where(id: params[:id]).first!
                                  ^^^^^^ `first!` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`.
    RUBY
  end

  it "accepts find_by and a block find over a list" do
    expect_no_offenses(<<~RUBY)
      @book = Current.grown_up.books.find_by(id: params[:book_id])
      chapters.find { |chapter| chapter.position == 1 }
      chapters.find(&:opening?)
    RUBY
  end

  it "accepts a lookup under an exception comment that gives a reason" do
    expect_no_offenses(<<~RUBY)
      # exception: the id comes from our own signed cookie, never from a tab
      Book.find(session[:book_id])
    RUBY
  end

  it "still flags a lookup under a bare exception comment" do
    expect_offense(<<~RUBY)
      # exception:
      Book.find(params[:id])
           ^^^^ `find` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`.
    RUBY
  end
end
