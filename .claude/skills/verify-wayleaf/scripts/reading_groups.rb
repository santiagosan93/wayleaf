require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"
require "uri"
require_relative "detached_nodes"

sub = ARGV.fetch(0, "reading-groups")
out = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
books_dir = ENV.fetch("BOOKS_DIR")
database_url = ENV.fetch("DATABASE_URL")
storage_root = File.join(ENV.fetch("ROOT", Dir.pwd), "storage")
FileUtils.mkdir_p(out)

Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 20

def settle
  attempts = 0
  begin
    yield
  rescue Selenium::WebDriver::Error::UnknownError
    attempts += 1
    retry if attempts < 3
    raise
  end
end

def psql(database_url, sql)
  `psql "#{database_url}" -Atc "#{sql}"`.strip
end

def shot(page, out, name)
  page.save_screenshot(File.join(out, "#{name}.png"))
  File.write(File.join(out, "#{name}.txt"), page.text)
end

def log(out, line)
  puts line
  File.open(File.join(out, "results.txt"), "a") { |file| file.puts(line) }
end

def check(out, label, condition)
  log(out, "#{condition ? "ok  " : "FAIL"} #{label}")
  raise "FAILED: #{label}" unless condition
end

def wait_for(database_url, sql, expected)
  40.times do
    return true if psql(database_url, sql) == expected
    sleep 0.25
  end
  false
end

def upload_and_approve(page, path, title, real)
  page.visit("/books/new")
  page.attach_file("epub", path, make_visible: true)
  page.assert_text("Check the chapters of #{title}")
  rows = settle do
    page.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).map((item) => [item.id, item.querySelector('p.font-medium').textContent.trim()])")
  end
  rows.each do |id, chapter_title|
    next if chapter_title =~ real

    page.within("##{id}") { page.check("remove_#{id}") }
  end
  page.click_button("Approve chapter list")
  page.assert_text("#{title} is in your library.")
end

File.write(File.join(out, "results.txt"), "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
page.current_window.resize_to(1280, 1000)
begin
  LibrarySetup.sign_in(page)
  page.assert_text("Alex Rivera")
  check(out, "the library starts empty (run this script first, on a fresh database)", page.has_text?("Your library is empty"))
  shot(page, out, "00-empty-library")

  upload_and_approve(page, File.join(books_dir, "gutenberg-16-peter-pan.epub"), "Peter Pan", /\AChapter [IVXL]+\./)
  page.assert_selector("[data-cover]", count: 1)
  shot(page, out, "01-library-with-peter-pan")
  peter_pan_id = psql(database_url, "select id from books where gutenberg_id = 16")
  shelf_id = psql(database_url, "select id from grown_up_books where book_id = #{peter_pan_id}")

  visited = []
  page.find("[data-cover='#{peter_pan_id}']").click
  page.assert_text("No reading groups yet")
  visited << URI(page.current_url).path
  shot(page, out, "02-screen-1-book")

  page.click_link("Make your first reading group")
  page.assert_text("Name this reading group")
  visited << URI(page.current_url).path
  shot(page, out, "03-screen-2-new-group-empty")
  page.fill_in("Name this reading group", with: "Bedtime with Mia")
  page.choose("4 to 5")
  shot(page, out, "03-screen-2-new-group-filled")
  page.click_button("Create reading group")
  page.assert_text("Start here")
  visited << URI(page.current_url).path
  shot(page, out, "04-screen-3-chapters")

  check(out, "first visit took three screens: #{visited.inspect}", visited.size == 3 && visited[0] == "/grown_up_books/#{shelf_id}" && visited[1] == "/grown_up_books/#{shelf_id}/reading_groups/new" && visited[2] =~ %r{\A/reading_groups/\d+\z})
  rows = settle do
    page.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).map((item) => [item.querySelector('span.text-right').textContent.trim(), item.querySelector('p.font-medium').textContent.trim(), item.querySelector('p.truncate').textContent.trim()])")
  end
  check(out, "17 chapters numbered 1..17 with a first line each", rows.map(&:first) == (1..17).map(&:to_s) && rows.all? { |_n, _t, line| line.length > 10 })
  check(out, "chapter 1 is #{rows.first[1].inspect}", rows.first[1].start_with?("Chapter I."))
  check(out, "exactly one 'Start here' hint, on chapter 1", page.all("li[id^='chapter_'] span", text: "Start here").size == 1 && page.find("li[id^='chapter_']:first-child").has_text?("Start here"))
  offered = page.all("li[id^='chapter_'] button:not([disabled])", text: "Make pack").size
  locked = page.all("li[id^='chapter_'] p", text: "Locked").size
  check(out, "2 'Make pack' buttons and 15 locked chapters, saw #{offered} and #{locked}", offered == 2 && locked == 15)
  check(out, "all six section checkboxes ticked on a new group", page.all("input[name='reading_group[sections][]'][type=checkbox]:checked").size == 6)
  mia_id = psql(database_url, "select id from reading_groups where name = 'Bedtime with Mia'")
  check(out, "Mia saved as 4 to 5, everyone", psql(database_url, "select age_range||'/'||score_mode from reading_groups where id = #{mia_id}") == "4_5/everyone")

  page.visit("/grown_up_books/#{shelf_id}")
  page.click_link("+ New reading group")
  page.fill_in("Name this reading group", with: "Saturdays with Leo")
  page.choose("8 to 10")
  page.choose("One team")
  page.click_button("Create reading group")
  page.assert_text("Saturdays with Leo")
  leo_id = psql(database_url, "select id from reading_groups where name = 'Saturdays with Leo'")
  page.visit("/grown_up_books/#{shelf_id}")
  page.assert_selector("li[id^='reading_group_']", count: 2)
  shot(page, out, "05-book-with-two-groups")
  check(out, "book page lists both groups with their ages", page.has_text?("Bedtime with Mia") && page.has_text?("Ages 4 to 5") && page.has_text?("Saturdays with Leo") && page.has_text?("Ages 8 to 10"))

  page.visit("/reading_groups/#{mia_id}")
  page.click_link("Edit group")
  page.assert_text("Edit reading group")
  shot(page, out, "06-edit-before")
  page.choose("6 to 7")
  page.choose("One team")
  page.click_button("Save changes")
  page.assert_text("Ages 6 to 7")
  page.assert_text("Saved.")
  shot(page, out, "07-edit-after-save")

  page.uncheck("Making")
  check(out, "unticking Making saves with no button click", wait_for(database_url, "select array_to_string(sections, ',') from reading_groups where id = #{mia_id}", "before_reading,during_reading,after_reading,thinking_and_talking,play"))
  page.assert_no_selector("input#section_making:checked")
  page.uncheck("Play")
  check(out, "unticking Play saves too", wait_for(database_url, "select array_to_string(sections, ',') from reading_groups where id = #{mia_id}", "before_reading,during_reading,after_reading,thinking_and_talking"))

  page.visit("/reading_groups/#{mia_id}")
  page.assert_text("Ages 6 to 7")
  shot(page, out, "08-mia-after-reload")
  ticked = page.all("input[name='reading_group[sections][]'][type=checkbox]:checked").map { |box| box[:value] }
  check(out, "after reload Mia shows 6 to 7, team, four sections: #{ticked.inspect}", page.has_text?("One team") && ticked == %w[ before_reading during_reading after_reading thinking_and_talking ])

  page.visit("/reading_groups/#{leo_id}")
  page.assert_text("Ages 8 to 10")
  leo_ticked = page.all("input[name='reading_group[sections][]'][type=checkbox]:checked").size
  shot(page, out, "09-leo-untouched")
  check(out, "Leo kept 8 to 10, team and all six sections", leo_ticked == 6 && page.has_text?("One team"))
  log(out, "db: #{psql(database_url, "select name, age_range, score_mode, array_to_string(sections, ',') from reading_groups order by id")}")

  upload_and_approve(page, File.join(books_dir, "peter-and-wendy.epub"), "Peter and Wendy", /\A[IVXL]+: /)
  wendy_id = psql(database_url, "select id from books where title = 'Peter and Wendy'")
  wendy_shelf = psql(database_url, "select id from grown_up_books where book_id = #{wendy_id}")
  page.visit("/grown_up_books/#{wendy_shelf}")
  page.click_link("Make your first reading group")
  page.fill_in("Name this reading group", with: "Doomed group")
  page.choose("11 to 13")
  page.click_button("Create reading group")
  page.assert_text("Start here")

  counts = "select (select count(*) from books where id = #{wendy_id}) || ',' || (select count(*) from chapters where book_id = #{wendy_id}) || ',' || (select count(*) from grown_up_books where book_id = #{wendy_id}) || ',' || (select count(*) from reading_groups where name = 'Doomed group') || ',' || (select count(*) from active_storage_attachments where record_type = 'Book' and record_id = #{wendy_id}) || ',' || (select count(*) from active_storage_blobs)"
  before = psql(database_url, counts)
  blob_keys = psql(database_url, "select b.key from active_storage_blobs b join active_storage_attachments a on a.blob_id = b.id where a.record_type = 'Book' and a.record_id = #{wendy_id}").split
  blob_paths = blob_keys.map { |key| File.join(storage_root, key[0, 2], key[2, 2], key) }
  log(out, "before removing: books,chapters,grown_up_books,groups,attachments,total_blobs = #{before}; blob keys #{blob_keys.inspect}")
  check(out, "uploaded book has cover and source file blobs on disk", blob_keys.size == 2 && blob_paths.all? { |path| File.exist?(path) })
  page.visit("/grown_up_books/#{wendy_shelf}")
  shot(page, out, "10-remove-before")
  page.accept_confirm { page.click_button("Remove book") }
  page.assert_text("Peter and Wendy is out of your library.")
  shot(page, out, "11-remove-after")
  check(out, "the jobs process finishes the queued purges", wait_for(ENV.fetch("DATABASE_URL"), "select count(*) from solid_queue_jobs where finished_at is null", "0"))
  after = psql(database_url, counts)
  log(out, "after removing:  books,chapters,grown_up_books,groups,attachments,total_blobs = #{after}")
  keys_left = psql(database_url, "select count(*) from active_storage_blobs where key in (#{blob_keys.map { |key| "'#{key}'" }.join(",")})")
  check(out, "book, chapters, grown-up book, group and attachments are gone", after.split(",").first(5) == %w[ 0 0 0 0 0 ])
  check(out, "its cover and source file blobs are gone from the table and the disk, with the cover's resized copy (#{before.split(",").last} blobs before, #{after.split(",").last} after)", keys_left == "0" && blob_paths.none? { |path| File.exist?(path) } && after.split(",").last.to_i < before.split(",").last.to_i - 1)
  check(out, "Peter Pan and Mia and Leo are untouched", psql(database_url, "select count(*) from books where gutenberg_id = 16") == "1" && psql(database_url, "select count(*) from reading_groups") == "2")

  page.visit("/grown_up_books/#{shelf_id}")
  page.accept_confirm { page.click_button("Remove book") }
  page.assert_text("Peter Pan is out of your library.")
  shot(page, out, "12-catalog-book-removed")
  check(out, "removing the catalog book keeps the book and chapters, drops its groups", psql(database_url, "select (select count(*) from books where gutenberg_id = 16) || ',' || (select count(*) from chapters where book_id = #{peter_pan_id}) || ',' || (select count(*) from reading_groups)") == "1,17,0")
  puts "READING-GROUPS PASS"
ensure
  page.quit
end
