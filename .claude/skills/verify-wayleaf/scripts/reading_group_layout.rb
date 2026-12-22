require "capybara"
require "selenium-webdriver"
require "fileutils"

LABEL = ARGV.fetch(0, "after")
OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "reading-group-layout"))
DB = ENV.fetch("DATABASE_URL")
WIDTHS = [ 375, 768, 1024, 1280 ]
LONG_NAME = "W" * 60

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 15

def q(sql) = `psql "#{DB}" -Atc "#{sql}"`.strip
def settle
  attempts = 0
  begin
    yield
  rescue Selenium::WebDriver::Error::WebDriverError
    attempts += 1
    retry if attempts < 3
    raise
  end
end

def set_window(page, width, height)
  page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: false)
end

def log(line) = (puts line; File.open("#{OUT}/#{LABEL}-results.txt", "a") { |file| file.puts line })

File.write("#{OUT}/#{LABEL}-results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

begin
  page.visit("/sign_in")
  page.click_button("Sign in with Google")
  page.assert_text("Your library")

  if q("select count(*) from books where title = 'Peter Pan' and chapters_approved_at is not null") == "0"
    page.visit("/books/new")
    page.attach_file("EPUB file", File.join(ENV.fetch("BOOKS_DIR"), "gutenberg-16-peter-pan.epub"), make_visible: true)
    page.click_button("Upload book")
    settle { page.assert_text("Check the chapters of Peter Pan") }
    rows = settle { page.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).map((item) => [item.id, item.querySelector('p.font-medium').textContent.trim()])") }
    rows.each do |id, title|
      page.within("##{id}") { page.check("remove_#{id}") } unless title =~ /\AChapter [IVXL]+\./
    end
    page.click_button("Approve chapter list")
    settle { page.assert_text("Peter Pan is in your library.") }
  end

  if q("select count(*) from reading_groups") == "0"
    book_id = q("select id from books where title = 'Peter Pan'")
    shelf_id = q("select id from grown_up_books where book_id = #{book_id}")
    [ "Bedtime with Mia", LONG_NAME ].each do |name|
      page.visit("/grown_up_books/#{shelf_id}/reading_groups/new")
      page.fill_in("Name this reading group", with: name)
      page.choose("4 to 5")
      page.click_button("Create reading group")
      settle { page.assert_text("Start here") }
    end
  end

  mia = q("select id from reading_groups where name = 'Bedtime with Mia'")
  long = q("select id from reading_groups where name = '#{LONG_NAME}'")
  shelf = q("select grown_up_book_id from reading_groups where id = #{mia}")
  pages = {
    "library" => "/", "add-book" => "/books/new", "book" => "/grown_up_books/#{shelf}",
    "new-group" => "/grown_up_books/#{shelf}/reading_groups/new",
    "group" => "/reading_groups/#{mia}", "group-long-name" => "/reading_groups/#{long}",
    "edit" => "/reading_groups/#{mia}/edit"
  }

  WIDTHS.each do |width|
    set_window(page, width, 900)
    pages.each do |name, path|
      page.visit(path)
      page.assert_selector("body")
      inner, client, scroll = page.evaluate_script("[window.innerWidth, document.documentElement.clientWidth, document.documentElement.scrollWidth]")
      fits = scroll <= client
      failures += 1 unless fits
      log("width #{width} #{name.ljust(16)} inner=#{inner} client=#{client} scroll=#{scroll} #{fits ? 'fits' : 'OVERFLOWS'}")
      page.save_screenshot("#{OUT}/#{LABEL}-#{width}-#{name}.png")
    end

    page.visit("/reading_groups/#{long}")
    edit_visible = page.evaluate_script("(() => { const r = [...document.querySelectorAll('a,button')].filter(e => /Edit group|Remove group/.test(e.textContent)).map(e => e.getBoundingClientRect().right); return Math.max(...r) <= document.documentElement.clientWidth })()")
    failures += 1 unless edit_visible
    log("width #{width} long-name Edit and Remove inside the window: #{edit_visible}")
  end

  [ 375, 500, 768, 900, 1024, 1280 ].each do |width|
    set_window(page, width, 700)
    page.visit("/reading_groups/#{mia}")
    page.execute_script("document.getElementById('section_play').scrollIntoView({block: 'center'})")
    sleep 0.3
    before_y = page.evaluate_script("Math.round(window.scrollY)")
    before_ticked = page.find("#section_play").checked?
    page.find("#section_play").click
    sleep 2
    after_y = page.evaluate_script("Math.round(window.scrollY)")
    saved = q("select 'play' = any(sections) from reading_groups where id = #{mia}")
    ui = page.find("#section_play").checked?
    kept = (before_y - after_y).abs <= 2
    consistent = (saved == "t") == ui
    failures += 1 unless kept && consistent
    log("tick at width #{width}: scrollY #{before_y} -> #{after_y} #{kept ? 'kept' : 'JUMPED'}, db=#{saved} ui=#{ui} was_ticked=#{before_ticked} #{consistent ? 'consistent' : 'MISMATCH'}")
    page.save_screenshot("#{OUT}/#{LABEL}-tick-#{width}.png")
  end

  set_window(page, 500, 900)
  [ 0, 30, 80, 150 ].each do |gap|
    page.visit("/reading_groups/#{mia}")
    page.execute_script("document.getElementById('section_making').click(); setTimeout(() => document.getElementById('section_before_reading').click(), #{gap})")
    sleep 2.5
    ui = page.all("input[name='reading_group[sections][]'][type=checkbox]:checked").map { |box| box[:value] }.sort
    db = q("select array_to_string(sections, ',') from reading_groups where id = #{mia}").split(",").sort
    agree = ui == db
    failures += 1 unless agree
    log("two quick ticks #{gap}ms apart: db=#{db.join(',')} ui=#{ui.join(',')} #{agree ? 'consistent' : 'MISMATCH'}")
  end
ensure
  page.quit
end

log(failures.zero? ? "LAYOUT PASS" : "LAYOUT FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
