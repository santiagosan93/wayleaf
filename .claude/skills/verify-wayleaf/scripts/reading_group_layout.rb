require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "slow_network"
require_relative "library_setup"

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
def set_window(page, width, height)
  page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: false)
end

def log(line) = (puts line; File.open("#{OUT}/#{LABEL}-results.txt", "a") { |file| file.puts line })

File.write("#{OUT}/#{LABEL}-results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)
  shelf = LibrarySetup.peter_pan_shelf(page)
  mia = LibrarySetup.group(page, shelf, "Bedtime with Mia")
  long = LibrarySetup.group(page, shelf, LONG_NAME)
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
  { "back to back" => [], "first save held" => [ 0 ] }.each do |how, hold|
    page.visit("/reading_groups/#{mia}")
    page.assert_selector("input#section_making")
    SlowNetwork.set(page, match: "/sections/", hold: hold)
    page.execute_script("document.getElementById('section_making').click(); document.getElementById('section_before_reading').click()")
    if hold.any?
      SlowNetwork.wait_for_log(page, /#0 .* held/)
      SlowNetwork.release(page, 0)
    end
    sleep 2.5
    ui = page.all("input[id^=section_][type=checkbox]:checked", minimum: 0).map { |box| box[:id].delete_prefix("section_") }.sort
    db = q("select array_to_string(sections, ',') from reading_groups where id = #{mia}").split(",").sort
    agree = ui == db
    failures += 1 unless agree
    log("two quick ticks, #{how}: db=#{db.join(',')} ui=#{ui.join(',')} #{agree ? 'consistent' : 'MISMATCH'}")
  end
ensure
  page.quit
end

log(failures.zero? ? "LAYOUT PASS" : "LAYOUT FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
