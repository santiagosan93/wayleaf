require_relative "detached_nodes"

module LibrarySetup
  def self.q(sql) = `psql "#{ENV.fetch("DATABASE_URL")}" -Atc "#{sql}"`.strip

  def self.sign_in(page)
    page.visit("/sign_in")
    page.click_button("Sign in with Google")
    page.assert_text("Your library")
  end

  def self.shelf_sql(gutenberg_id)
    "select gb.id from grown_up_books gb join books b on b.id = gb.book_id join grown_ups g on g.id = gb.grown_up_id " \
      "where b.gutenberg_id = #{gutenberg_id} and b.chapters_approved_at is not null and g.google_uid = '#{ENV.fetch("WAYLEAF_FAKE_GOOGLE_UID", "fake-google-uid")}'"
  end

  def self.upload(page, file, title, keep: //)
    page.visit("/books/new")
    page.attach_file("EPUB file", File.join(ENV.fetch("BOOKS_DIR"), file), make_visible: true)
    page.click_button("Upload book")
    page.assert_text(/Check the chapters of #{title}|#{title} is in your library\./)
    return unless page.has_button?("Approve chapter list", wait: 0)

    rows = page.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).map((item) => [item.id, item.querySelector('p.font-medium').textContent.trim()])")
    rows.each { |id, chapter| page.within("##{id}") { page.check("remove_#{id}") } unless chapter =~ keep }
    page.click_button("Approve chapter list")
    page.assert_text("#{title} is in your library.")
  end

  def self.peter_pan_shelf(page)
    upload(page, "gutenberg-16-peter-pan.epub", "Peter Pan", keep: /\AChapter [IVXL]+\./) if q(shelf_sql(16)).empty?
    q(shelf_sql(16))
  end

  LONG_TITLE = "L" * 60
  LONG_BOOK = "long-title-45.epub"

  def self.long_book_shelf(page)
    sql = "select gb.id from grown_up_books gb join books b on b.id = gb.book_id where b.title = '#{LONG_TITLE}' and b.chapters_approved_at is not null"
    shelf = q(sql)
    return shelf unless shelf.empty?

    file = File.join(ENV.fetch("BOOKS_DIR"), LONG_BOOK)
    system("ruby", File.join(__dir__, "make_epub.rb"), file, LONG_TITLE, "A" * 60, "45", exception: true) unless File.exist?(file)
    upload(page, LONG_BOOK, LONG_TITLE)
    q(sql)
  end

  def self.group_id(shelf, name)
    q("select id from reading_groups where grown_up_book_id = #{shelf} and name = '#{name}' order by id limit 1")
  end

  def self.group(page, shelf, name)
    existing = group_id(shelf, name)
    return existing unless existing.empty?

    page.visit("/grown_up_books/#{shelf}/reading_groups/new")
    page.fill_in("Name this reading group", with: name)
    page.choose("4 to 5")
    page.click_button("Create reading group")
    page.assert_text("Start here")
    group_id(shelf, name)
  end
end
