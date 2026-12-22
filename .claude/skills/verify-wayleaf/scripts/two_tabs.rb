require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "two-tabs"))
FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 15

def q(sql) = LibrarySetup.q(sql)
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

def browser
  page = Capybara::Session.new(:selenium_chrome_headless)
  page.config.app_host = ENV.fetch("VERIFY_URL")
  LibrarySetup.sign_in(page)
  page
end

def upload_wendy(page)
  page.visit("/books/new")
  page.attach_file("EPUB file", File.join(ENV.fetch("BOOKS_DIR"), "peter-and-wendy.epub"), make_visible: true)
  page.click_button("Upload book")
  page.click_button("Approve chapter list")
  page.assert_text("Peter and Wendy is in your library.")
  q("select gb.id from grown_up_books gb join books b on b.id = gb.book_id where b.title = 'Peter and Wendy' order by gb.id desc limit 1")
end

def at_once(*actions)
  start = Queue.new
  threads = actions.map { |action| Thread.new { start.pop; action.call } }
  actions.size.times { start << :go }
  threads.each(&:join)
end

def status_of(page)
  page.has_text?("We're sorry, but something went wrong", wait: 0) ? "500 page" : page.current_path
end

File.write("#{OUT}/results.txt", "")
log_start = File.size(File.join(ENV.fetch("VERIFY_DIR"), "server.log"))
failures = 0
a = browser
b = browser

begin
  shelf = LibrarySetup.peter_pan_shelf(a)
  group = LibrarySetup.group(a, shelf, "Two tabs group")
  q("update reading_groups set name = 'Two tabs group', age_range = '4_5' where id = #{group}")

  a.visit("/reading_groups/#{group}/edit")
  b.visit("/reading_groups/#{group}/edit")
  a.fill_in("Name this reading group", with: "Two tabs group renamed")
  a.click_button("Save changes")
  a.assert_text("Saved.")
  b.choose("8 to 10")
  b.click_button("Save changes")
  stale = b.has_text?("This group was changed somewhere else while you were editing, so nothing was saved.")
  kept = b.find_field("8 to 10", visible: :all).checked? && b.find_field("Name this reading group").value == "Two tabs group"
  b.save_screenshot("#{OUT}/edit-stale-tab-b.png")
  db = q("select name || ' | ' || age_range from reading_groups where id = #{group}")
  ok = stale && kept && db == "Two tabs group renamed | 4_5"
  failures += 1 unless ok
  log("edit form in two tabs: A renamed, then B changed only the age range -> stale message=#{stale} B kept what was typed=#{kept} db=#{db} #{ok ? 'PASS' : 'FAIL'}")

  b.click_button("Save changes")
  b.assert_text("Saved.")
  db = q("select name || ' | ' || age_range from reading_groups where id = #{group}")
  log("  B saved again on purpose -> db=#{db}")

  2.times do |round|
    wendy = upload_wendy(a)
    a.visit("/grown_up_books/#{wendy}")
    b.visit("/grown_up_books/#{wendy}")
    at_once(-> { a.accept_confirm { a.click_button("Remove Peter and Wendy") } }, -> { b.accept_confirm { b.click_button("Remove Peter and Wendy") } })
    a.assert_text("out of your library")
    b.assert_text("out of your library")
    pages = [ status_of(a), status_of(b) ]
    left = q("select count(*) from grown_up_books where id = #{wendy}")
    ok = pages == [ "/", "/" ] && left == "0"
    failures += 1 unless ok
    log("remove the same uploaded book from two tabs at once (run #{round + 1}): tabs landed on #{pages.inspect}, notices #{[ a.find('[role=status]').text, b.find('[role=status]').text ].inspect}, grown-up book rows left=#{left} #{ok ? 'PASS' : 'FAIL'}")
  end

  2.times do |round|
    wendy = upload_wendy(a)
    a.visit("/grown_up_books/#{wendy}/reading_groups/new")
    a.fill_in("Name this reading group", with: "Created while removed")
    a.choose("4 to 5")
    b.visit("/grown_up_books/#{wendy}")
    at_once(-> { a.click_button("Create reading group") }, -> { b.accept_confirm { b.click_button("Remove Peter and Wendy") } })
    b.assert_text("out of your library")
    sleep 1
    landed = status_of(a)
    groups = q("select count(*) from reading_groups where grown_up_book_id = #{wendy}")
    ok = landed != "500 page" && groups == "0"
    failures += 1 unless ok
    a.save_screenshot("#{OUT}/create-during-remove-#{round + 1}.png")
    log("create a group while the book is removed (run #{round + 1}): creating tab landed on #{landed} (title #{a.title.inspect}), groups left=#{groups} #{ok ? 'PASS' : 'FAIL'}")
  end

  wendy = upload_wendy(a)
  a.visit("/grown_up_books/#{wendy}/reading_groups/new")
  a.fill_in("Name this reading group", with: "Created after removal")
  a.choose("4 to 5")
  b.visit("/grown_up_books/#{wendy}")
  b.accept_confirm { b.click_button("Remove Peter and Wendy") }
  b.assert_text("out of your library")
  before_click = File.size(File.join(ENV.fetch("VERIFY_DIR"), "server.log"))
  a.click_button("Create reading group")
  sleep 1
  after_post = File.binread(File.join(ENV.fetch("VERIFY_DIR"), "server.log"))[before_click..].split(%r{Started POST "/grown_up_books/\d+/reading_groups"}, 2).last
  answered = after_post.to_s[/Completed \d{3}/]
  ok = answered == "Completed 404" && q("select count(*) from reading_groups where grown_up_book_id = #{wendy}") == "0"
  failures += 1 unless ok
  a.save_screenshot("#{OUT}/create-after-remove.png")
  log("create a group from a tab opened before the book was removed: server #{answered} (title #{a.title.inspect}) #{ok ? 'PASS' : 'FAIL'}")
ensure
  a.quit
  b.quit
end

server_errors = File.binread(File.join(ENV.fetch("VERIFY_DIR"), "server.log"))[log_start..].lines.grep(/Completed 500/)
failures += server_errors.size
log("500s in server.log during this run: #{server_errors.size}")
log(failures.zero? ? "TWO-TABS PASS" : "TWO-TABS FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
