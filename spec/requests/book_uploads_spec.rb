require "rails_helper"

RSpec.describe "Uploading hostile EPUBs" do
  let(:svg) { %(<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><script>alert(1)</script><rect width="10" height="10"/></svg>) }

  def sign_in_as(name, email)
    mock_google_sign_in(name: name, email: email)
    get "/auth/google_oauth2/callback"
  end

  def upload(path)
    post books_path, params: { epub: uploaded_epub(path) }
  end

  it "keeps the search page and both libraries working after an SVG is sent as a cover for a catalog book" do
    sign_in_as("Alex Rivera", "alex@example.com")
    upload build_epub(identifier: "http://www.gutenberg.org/11", title: "Alice", cover: true, extra_files: { "OEBPS/cover.png" => svg })
    book = Book.find_by!(gutenberg_id: 11)
    book.approve_chapters!

    expect(book.cover).not_to be_attached
    get root_path
    expect(response).to have_http_status(:ok)
    get new_book_path(q: "Alice")
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Alice")

    sign_in_as("Sam Lee", "sam@example.com")
    get new_book_path(q: "Alice")
    expect(response).to have_http_status(:ok)
    get root_path
    expect(response).to have_http_status(:ok)
  end

  it "renders a stored cover that cannot be resized as the placeholder" do
    sign_in_as("Alex Rivera", "alex@example.com")
    grown_up = GrownUp.find_by!(email: "alex@example.com")
    book = create_book(uploader: grown_up, title: "Odd Cover")
    book.cover.attach(io: StringIO.new(svg), filename: "cover.svg", content_type: "image/svg+xml")
    grown_up.grown_up_books.create!(book: book)

    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Odd Cover")
  end

  it "refuses a UTF-16 billion-laughs package with a message and stores nothing" do
    sign_in_as("Alex Rivera", "alex@example.com")
    laughs = %(<!DOCTYPE l [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;"><!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;">]>)
    package = %(<?xml version="1.0" encoding="UTF-16"?>#{laughs}<package><metadata><title>&c;</title></metadata></package>).encode("UTF-16")

    expect { upload build_epub(extra_files: { "OEBPS/content.opf" => package }) }.not_to change(Book, :count)

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq("This EPUB uses features Wayleaf doesn't accept.")
  end

  it "refuses an unreadable encryption file as DRM and stores nothing" do
    sign_in_as("Alex Rivera", "alex@example.com")

    expect { upload build_epub(encryption: "\x00\x01 not xml at all <<<") }.not_to change(Book, :count)

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to match(/locked with DRM/)
  end

  it "refuses a small file that unpacks to too much chapter text and stores nothing" do
    sign_in_as("Alex Rivera", "alex@example.com")
    stub_const("Epub::Reader::MAX_SPINE_FILE_BYTES", 2_000)
    big = [ { title: "Long", body: "word " * 1_000 } ]

    expect { upload build_epub(chapters: big) }.not_to change(Book, :count)

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq("This EPUB is too large to read.")
  end

  describe "hostile chapter markup" do
    before { sign_in_as("Alex Rivera", "alex@example.com") }

    it "refuses a chapter nested thousands of levels deep without a server error" do
      deep = [ { title: "Deep", body: "<div>" * 5_000 + "deep" + "</div>" * 5_000 } ]

      expect { upload build_epub(chapters: deep) }.not_to change(Book, :count)

      expect(response).to redirect_to(new_book_path)
      expect(flash[:alert]).to eq("Wayleaf couldn't read this EPUB.")
    end

    it "refuses an element with a thousand attributes without a server error" do
      attributes = Array.new(1_000) { |index| %(a#{index}="1") }.join(" ")

      expect { upload build_epub(chapters: [ { title: "Attrs", body: "</p><p #{attributes}>attrs" } ]) }.not_to change(Book, :count)

      expect(response).to redirect_to(new_book_path)
      expect(flash[:alert]).to eq("Wayleaf couldn't read this EPUB.")
    end

    it "refuses a markup bomb quickly, before parsing it" do
      chapters = Array.new(3) { |index| { title: "Empty #{index}", body: "<i></i>" * 430_000 } }
      path = build_epub(chapters: chapters)
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      expect { upload path }.not_to change(Book, :count)

      expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 1
      expect(response).to redirect_to(new_book_path)
      expect(flash[:alert]).to eq("This EPUB is too large to read.")
    end
  end

  it "keeps a huge truncated GIF cover and a very long title from causing a 500 through approval, a second add, and a re-upload" do
    gif = "GIF89a".b + [ 30_000, 30_000, 0xF0, 0, 0 ].pack("vvCCC") + "\x00\x00\x00\xFF\xFF\xFF".b + ",".b + [ 0, 0, 30_000, 30_000, 0 ].pack("vvvvC")
    sign_in_as("Alex Rivera", "alex@example.com")
    upload build_epub(identifier: "http://www.gutenberg.org/11", title: "Long " * 1_000, cover: true, extra_files: { "OEBPS/cover.png" => gif })
    book = Book.find_by!(gutenberg_id: 11)
    expect(book.cover).not_to be_attached
    expect(book.title.length).to be <= 200

    post book_chapter_approval_path(book)
    expect(response).to have_http_status(:found)
    get root_path
    expect(response).to have_http_status(:ok)

    sign_in_as("Sam Lee", "sam@example.com")
    post grown_up_books_path, params: { book_id: book.id }
    expect(response).to have_http_status(:found)
    upload build_epub(identifier: "http://www.gutenberg.org/11", title: "Long " * 1_000)
    expect(response).to have_http_status(:found)
    get root_path
    expect(response).to have_http_status(:ok)
  end
end
