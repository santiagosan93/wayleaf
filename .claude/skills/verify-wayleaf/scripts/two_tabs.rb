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

SERVER_LOG = File.join(ENV.fetch("VERIFY_DIR"), "server.log")

def upload_wendy(page)
  settle(page)
  LibrarySetup.upload(page, "peter-and-wendy.epub", "Peter and Wendy")
  q("select gb.id from grown_up_books gb join books b on b.id = gb.book_id where b.title = 'Peter and Wendy' order by gb.id desc limit 1")
end

def at_once(*actions)
  start = Queue.new
  threads = actions.map { |action| Thread.new { start.pop; action.call } }
  actions.size.times { start << :go }
  threads.each(&:join)
end

def settle(*tabs)
  tabs.each do |tab|
    settled = 300.times.any? do
      next true if tab.evaluate_script("document.readyState === 'complete' && !document.querySelector('[aria-busy]')")

      sleep 0.05
      false
    end
    raise "#{tab.current_url} never settled" unless settled
  end
end

def notice(tab)
  settle(tab)
  tab.evaluate_script("document.querySelector('[role=status]')?.textContent.trim()")
end

def status_of(page)
  settle(page)
  page.has_text?("We're sorry, but something went wrong", wait: 0) ? "500 page" : page.current_path
end

File.write("#{OUT}/results.txt", "")
log_start = File.size(SERVER_LOG)
failures = 0
a = browser
b = browser

begin
  shelf = LibrarySetup.peter_pan_shelf(a)
  group = LibrarySetup.group(a, shelf, "Two tabs group")
  q("update reading_groups set name = 'Two tabs group', age_range = '4_5' where id = #{group}")

  2.times do |round|
    q("update reading_groups set name = 'Two tabs group', age_range = '4_5' where id = #{group}")
    a.visit("/reading_groups/#{group}/edit")
    b.visit("/reading_groups/#{group}/edit")
    settle(a, b)
    a.fill_in("Name this reading group", with: "Two tabs group renamed")
    a.click_button("Save changes")
    a.assert_text("Saved.")
    b.choose("8 to 10")
    b.click_button("Save changes")
    saved = b.has_text?("Saved.")
    db = q("select name || ' | ' || age_range from reading_groups where id = #{group}")
    ok = saved && db == "Two tabs group renamed | 8_10"
    failures += 1 unless ok
    log("edit form in two tabs, different fields (run #{round + 1}): A renamed, then B changed only the age range -> B saved=#{saved} db=#{db} #{ok ? 'PASS' : 'FAIL'}")

    q("update reading_groups set name = 'Two tabs group', age_range = '4_5' where id = #{group}")
    a.visit("/reading_groups/#{group}/edit")
    b.visit("/reading_groups/#{group}/edit")
    settle(a, b)
    a.fill_in("Name this reading group", with: "Renamed in A")
    a.choose("6 to 7")
    a.click_button("Save changes")
    a.assert_text("Saved.")
    b.fill_in("Name this reading group", with: "Renamed in B")
    b.click_button("Save changes")
    stale = b.has_text?("This group was changed somewhere else while you were editing, so nothing was saved.")
    shown = b.has_field?("Name this reading group", with: "Renamed in B", wait: 0) && b.has_checked_field?("6 to 7", visible: :all, wait: 0)
    first = q("select name || ' | ' || age_range from reading_groups where id = #{group}")
    b.save_screenshot("#{OUT}/edit-clash-tab-b-#{round + 1}.png")
    b.click_button("Save changes")
    b.assert_text("Saved.")
    again = q("select name || ' | ' || age_range from reading_groups where id = #{group}")
    ok = stale && shown && first == "Renamed in A | 6_7" && again == "Renamed in B | 6_7"
    failures += 1 unless ok
    log("edit form in two tabs, same field (run #{round + 1}): A renamed and changed the age range, B renamed -> stale message=#{stale} B shows its name and A's age=#{shown} db after B's first save=#{first} after save again=#{again} #{ok ? 'PASS' : 'FAIL'}")
  end

  2.times do |round|
    doomed = LibrarySetup.group(a, shelf, "Removed twice #{round}")
    a.visit("/reading_groups/#{doomed}")
    b.visit("/reading_groups/#{doomed}")
    at_once(-> { a.accept_confirm { a.click_button("Remove group") } }, -> { b.accept_confirm { b.click_button("Remove group") } })
    settle(a, b)
    told = [ a, b ].map { |tab| tab.has_css?("[role=status]", text: /is removed|has been removed/) && notice(tab) }
    left = q("select count(*) from reading_groups where id = #{doomed}")
    ok = told.all? && left == "0" && [ status_of(a), status_of(b) ].none?("500 page")
    failures += 1 unless ok
    log("remove the same group from two tabs at once (run #{round + 1}): notices #{told.inspect}, pages #{[ a.current_path, b.current_path ].inspect}, rows left=#{left} #{ok ? 'PASS' : 'FAIL'}")

    doomed = LibrarySetup.group(a, shelf, "Removed under an open form #{round}")
    a.visit("/reading_groups/#{doomed}/edit")
    b.visit("/reading_groups/#{doomed}")
    b.accept_confirm { b.click_button("Remove group") }
    b.assert_text("is removed")
    a.fill_in("Name this reading group", with: "Saved after removal")
    a.click_button("Save changes")
    told = a.has_css?("[role=status]", text: "That reading group has been removed.")
    ok = told && a.current_path == "/"
    failures += 1 unless ok
    log("save an edit form after another tab removed the group (run #{round + 1}): landed on #{a.current_path}, told=#{told} #{ok ? 'PASS' : 'FAIL'}")

    doomed = LibrarySetup.group(a, shelf, "Removed in a stale tab #{round}")
    a.visit("/reading_groups/#{doomed}")
    b.visit("/reading_groups/#{doomed}")
    b.accept_confirm { b.click_button("Remove group") }
    b.assert_text("is removed")
    a.accept_confirm { a.click_button("Remove group") }
    told = a.has_css?("[role=status]", text: "That reading group has been removed.")
    ok = told && a.current_path == "/"
    failures += 1 unless ok
    log("remove a group from a tab opened before another tab removed it (run #{round + 1}): landed on #{a.current_path}, told=#{told} #{ok ? 'PASS' : 'FAIL'}")
  end

  2.times do |round|
    wendy = upload_wendy(a)
    a.visit("/grown_up_books/#{wendy}")
    b.visit("/grown_up_books/#{wendy}")
    at_once(-> { a.accept_confirm { a.click_button("Remove book") } }, -> { b.accept_confirm { b.click_button("Remove book") } })
    settle(a, b)
    a.assert_text("out of your library")
    b.assert_text("out of your library")
    pages = [ status_of(a), status_of(b) ]
    left = q("select count(*) from grown_up_books where id = #{wendy}")
    ok = pages == [ "/", "/" ] && left == "0"
    failures += 1 unless ok
    log("remove the same uploaded book from two tabs at once (run #{round + 1}): tabs landed on #{pages.inspect}, notices #{[ notice(a), notice(b) ].inspect}, grown-up book rows left=#{left} #{ok ? 'PASS' : 'FAIL'}")
  end

  2.times do |round|
    wendy = upload_wendy(a)
    a.visit("/grown_up_books/#{wendy}/reading_groups/new")
    a.fill_in("Name this reading group", with: "Created while removed")
    a.choose("4 to 5")
    b.visit("/grown_up_books/#{wendy}")
    at_once(-> { a.click_button("Create reading group") }, -> { b.accept_confirm { b.click_button("Remove book") } })
    b.assert_text("out of your library")
    settle(a, b)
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
  b.accept_confirm { b.click_button("Remove book") }
  b.assert_text("out of your library")
  a.click_button("Create reading group")
  told = a.has_css?("[role=status]", text: "That book is already out of your library.")
  ok = told && a.current_path == "/" && q("select count(*) from reading_groups where grown_up_book_id = #{wendy}") == "0"
  failures += 1 unless ok
  a.save_screenshot("#{OUT}/create-after-remove.png")
  log("create a group from a tab opened before the book was removed: landed on #{a.current_path}, told=#{told} #{ok ? 'PASS' : 'FAIL'}")
ensure
  a.quit
  b.quit
end

server_errors = File.binread(SERVER_LOG)[log_start..].lines.grep(/Completed 500/)
failures += server_errors.size
log("500s in server.log during this run: #{server_errors.size}")
log(failures.zero? ? "TWO-TABS PASS" : "TWO-TABS FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
