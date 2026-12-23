require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "slow_network"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "write-failures"))
TOAST = "[data-write-failure-target=message]:not([hidden])"
STALE = "This page was open too long. Check your changes and save again."

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 10

def q(sql) = LibrarySetup.q(sql)
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

def eventually(tries: 50)
  tries.times do
    return true if yield

    sleep 0.1
  end
  false
end

File.write("#{OUT}/results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

sign_out_and_in_elsewhere = lambda do
  other = page.open_new_window
  page.within_window(other) do
    page.visit("/")
    page.click_button("Sign out")
    page.assert_text("You're signed out.")
    LibrarySetup.sign_in(page)
  end
  other.close
end

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)
  shelf = LibrarySetup.peter_pan_shelf(page)
  group = LibrarySetup.group(page, shelf, "Failing saves")
  db = -> { q("select count(*) || ' groups ' || string_agg(name || ':' || age_range, ',' order by id) from reading_groups where grown_up_book_id = #{shelf}") }

  failing = {
    "offline" => { break: ->(_) { SlowNetwork.offline(page, true) }, mend: -> { SlowNetwork.offline(page, false) }, says: -> { page.has_css?(TOAST, wait: 10) } },
    "500" => { break: ->(path) { SlowNetwork.set(page, match: path, status: 500) }, mend: -> { SlowNetwork.set(page, match: nil) }, says: -> { page.has_css?(TOAST, wait: 10) } },
    "stale token" => { break: ->(_) { sign_out_and_in_elsewhere.call }, mend: -> {}, says: -> { page.has_css?("#flash", text: STALE, wait: 10) && page.has_no_css?(TOAST, wait: 0) } }
  }

  forms = {
    "edit form" => { open: "/reading_groups/#{group}/edit", path: "/reading_groups/#{group}", button: "Save changes" },
    "new-group form" => { open: "/grown_up_books/#{shelf}/reading_groups/new", path: "/reading_groups", button: "Create reading group" }
  }

  forms.each do |form, setup|
    failing.each do |name, how|
      2.times do |round|
        page.visit(setup[:open])
        typed = "Typed while #{name} #{round + 1}"
        page.fill_in("Name this reading group", with: typed)
        page.choose("8 to 10")
        before = db.call
        how[:break].call(setup[:path])
        page.click_button(setup[:button])
        said = how[:says].call
        restored = page.has_button?(setup[:button], disabled: false, wait: 5)
        kept = page.has_field?("Name this reading group", with: typed, wait: 0) && page.has_checked_field?("8 to 10", visible: :all, wait: 0)
        unchanged = db.call == before
        page.save_screenshot("#{OUT}/#{form.tr(' ', '-')}-#{name.tr(' ', '-')}-#{round + 1}.png")
        how[:mend].call
        saved_again = true
        if name == "stale token"
          page.click_button(setup[:button])
          saved_again = page.has_text?(form == "edit form" ? "Saved." : "#{typed} is ready", wait: 10) && db.call.include?("#{typed}:8_10")
        end
        ok = said && restored && kept && unchanged && saved_again
        failures += 1 unless ok
        log("#{form}, #{name} (run #{round + 1}): message=#{said} button back=#{restored} typed kept=#{kept} db unchanged=#{unchanged}#{" saved when pressed again=#{saved_again}" if name == 'stale token'} #{ok ? 'PASS' : 'FAIL'}")
        q("update reading_groups set name = 'Failing saves', age_range = '4_5' where id = #{group}")
      end
    end
  end

  buttons = {
    "Remove group" => { open: -> { "/reading_groups/#{LibrarySetup.group(page, shelf, 'Failing saves')}" }, path: "/reading_groups/", confirm: true, kept: -> { !LibrarySetup.group_id(shelf, "Failing saves").empty? } },
    "Remove book" => { open: -> { "/grown_up_books/#{shelf}" }, path: "/grown_up_books/", confirm: true, kept: -> { !q("select 1 from grown_up_books where id = #{shelf}").empty? } },
    "Make pack" => { open: -> { "/reading_groups/#{LibrarySetup.group(page, shelf, 'Failing saves')}" }, path: "/pack", confirm: false, first: true, kept: -> { q("select count(*) from chapter_packs") == "0" } },
    "Sign out" => { open: -> { "/grown_up_books/#{shelf}" }, path: "/sign_out", confirm: false, kept: -> { page.has_button?("Sign out", wait: 0) } }
  }

  buttons.each do |button, setup|
    failing.each do |name, how|
      2.times do |round|
        page.visit(setup[:open].call)
        how[:break].call(setup[:path])
        if setup[:first] then page.first(:button, button).click
        elsif setup[:confirm] then page.accept_confirm { page.click_button(button) }
        else page.click_button(button)
        end
        said = how[:says].call
        restored = page.has_button?(button, disabled: false, wait: 5)
        kept = setup[:kept].call
        page.save_screenshot("#{OUT}/#{button.downcase.tr(' ', '-')}-#{name.tr(' ', '-')}-#{round + 1}.png")
        how[:mend].call
        ok = said && restored && kept
        failures += 1 unless ok
        log("#{button}, #{name} (run #{round + 1}): message=#{said} button back=#{restored} nothing removed or signed out=#{kept} #{ok ? 'PASS' : 'FAIL'}")
      end
    end
  end

  2.times do |round|
    group = LibrarySetup.group(page, shelf, "Failing saves")
    q("update reading_groups set sections = '{play}' where id = #{group}")
    page.visit("/reading_groups/#{group}")
    sign_out_and_in_elsewhere.call
    page.uncheck("section_play")
    said = page.has_css?("#flash", text: STALE, wait: 10)
    db_after = q("select array_to_string(sections, ',') from reading_groups where id = #{group}")
    screen = page.has_checked_field?("section_play", wait: 5)
    page.uncheck("section_play")
    recovered = eventually { q("select array_to_string(sections, ',') from reading_groups where id = #{group}").empty? }
    ok = said && db_after == "play" && screen && recovered
    failures += 1 unless ok
    log("tick, stale token (run #{round + 1}): message=#{said} db=#{db_after.inspect} screen matches db=#{screen} next tick saved=#{recovered} #{ok ? 'PASS' : 'FAIL'}")
  end

  page.visit("/reading_groups/#{LibrarySetup.group(page, shelf, 'Failing saves')}/edit")
  page.fill_in("Name this reading group", with: "Typed before the session expired")
  page.driver.browser.manage.delete_all_cookies
  page.click_button("Save changes")
  page.assert_text("You were signed out. Sign in again to carry on.")
  log("edit form, expired session (recorded only): landed on #{page.current_path} saying the grown-up was signed out; the typed name is not kept")
  LibrarySetup.sign_in(page)
ensure
  page.quit
end

log(failures.zero? ? "WRITE-FAILURES PASS" : "WRITE-FAILURES FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
