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

  def self.peter_pan_shelf(page)
    shelf = q(shelf_sql(16))
    return shelf unless shelf.empty?

    page.visit("/books/new")
    page.attach_file("EPUB file", File.join(ENV.fetch("BOOKS_DIR"), "gutenberg-16-peter-pan.epub"), make_visible: true)
    page.click_button("Upload book")
    page.assert_text(/Check the chapters of Peter Pan|Peter Pan is in your library\./)

    if page.has_button?("Approve chapter list", wait: 0)
      rows = page.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).map((item) => [item.id, item.querySelector('p.font-medium').textContent.trim()])")
      rows.each { |id, title| page.within("##{id}") { page.check("remove_#{id}") } unless title =~ /\AChapter [IVXL]+\./ }
      page.click_button("Approve chapter list")
      page.assert_text("Peter Pan is in your library.")
    end

    q(shelf_sql(16))
  end

  def self.group(page, shelf, name)
    existing = q("select id from reading_groups where grown_up_book_id = #{shelf} and name = '#{name}' order by id limit 1")
    return existing unless existing.empty?

    page.visit("/grown_up_books/#{shelf}/reading_groups/new")
    page.fill_in("Name this reading group", with: name)
    page.choose("4 to 5")
    page.click_button("Create reading group")
    page.assert_text("Start here")
    q("select id from reading_groups where grown_up_book_id = #{shelf} and name = '#{name}' order by id limit 1")
  end
end
