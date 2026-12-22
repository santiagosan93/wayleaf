require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "slow_network"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "pr3-autosave-race"))
KEYS = %w[ before_reading during_reading after_reading thinking_and_talking making play ]
MESSAGE = "[data-section-autosave-target=message]:not([hidden])"

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 15

def q(sql) = LibrarySetup.q(sql)
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

def screen_keys(page)
  page.all("input[id^=section_][type=checkbox]:checked", minimum: 0).map { |box| box[:id].delete_prefix("section_") }.sort
end

def db_keys(group_id)
  q("select array_to_string(sections, ',') from reading_groups where id = #{group_id}").split(",").sort
end

def click(page, *keys)
  page.execute_script(keys.map { |key| "document.getElementById('section_#{key}').click()" }.join(";"))
end

def expected_after(start, clicks)
  odd = clicks.tally.select { |_, count| count.odd? }.keys
  ((start - odd) + (odd - start)).sort
end

def open_group(page, group_id, sections)
  q("update reading_groups set sections = '{#{sections.join(',')}}' where id = #{group_id}")
  page.visit("/reading_groups/#{group_id}")
  page.assert_selector("input#section_play")
end

File.write("#{OUT}/results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

judge = lambda do |name, group_id, expected|
  sleep 2
  screen = screen_keys(page)
  db = db_keys(group_id)
  page.visit("/reading_groups/#{group_id}")
  reloaded = screen_keys(page)
  agree = screen == db && db == expected && reloaded == db
  failures += 1 unless agree
  log("#{name}: screen=#{screen.join(',')} db=#{db.join(',')} expected=#{expected.join(',')} after-reload=#{reloaded.join(',')} #{agree ? 'AGREE' : 'MISMATCH'}")
end

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)
  group_id = LibrarySetup.group(page, LibrarySetup.peter_pan_shelf(page), "Bedtime with Mia")

  back_to_back = {
    "untick Making and Play back to back" => %w[ making play ],
    "same box twice" => %w[ making making ],
    "same box three times" => %w[ play play play ],
    "same box twice, then another" => %w[ making making play ],
    "all six" => KEYS,
    "all six twice" => KEYS + KEYS
  }

  back_to_back.each do |name, clicks|
    2.times do |round|
      open_group(page, group_id, KEYS)
      click(page, *clicks)
      judge.call("#{name} (run #{round + 1})", group_id, expected_after(KEYS, clicks))
    end
  end

  held = {
    "slow first save, untick Making then Play while it is held" => [ "honor", %w[ play ] ],
    "slow first save arrives late, untick Making, untick Play, re-tick Making" => [ "late", %w[ play making ] ]
  }

  held.each do |name, (abort, while_held)|
    2.times do |round|
      open_group(page, group_id, KEYS)
      SlowNetwork.set(page, match: "/sections/", hold: [ 0 ], abort: abort)
      click(page, "making")
      SlowNetwork.wait_for_log(page, /#0 .* held/)

      while_held.each do |key|
        click(page, key)
        sleep 0.3
      end

      SlowNetwork.release(page, 0)
      sleep 0.5
      log("  network: #{SlowNetwork.log(page).inspect}")
      judge.call("#{name} (run #{round + 1})", group_id, expected_after(KEYS, [ "making", *while_held ]))
    end
  end

  other_tab = Capybara::Session.new(:selenium_chrome_headless)
  other_tab.config.app_host = ENV.fetch("VERIFY_URL")
  LibrarySetup.sign_in(other_tab)

  2.times do |round|
    open_group(page, group_id, KEYS)
    other_tab.visit("/reading_groups/#{group_id}")
    click(other_tab, "play")
    sleep 1
    SlowNetwork.set(page, match: "/sections/", hold: [ 0 ])
    click(page, "making")
    SlowNetwork.wait_for_log(page, /#0 .* held/)
    click(page, "play")
    sleep 0.3
    click(page, "play")
    sleep 0.3
    SlowNetwork.release(page, 0)
    sleep 0.5
    log("  network: #{SlowNetwork.log(page).inspect}")
    judge.call("stale tab: another tab unticked Play, this tab holds Making, then unticks and re-ticks Play (run #{round + 1})", group_id, (KEYS - %w[ making ]).sort)
  end
  other_tab.quit

  not_saved = -> { page.has_css?(MESSAGE, text: "Not saved, try again.", wait: 5) }
  failed_saves = {
    "offline" => [ -> { SlowNetwork.offline(page, true) }, -> { SlowNetwork.offline(page, false) }, not_saved ],
    "422 from a stale form token, which reloads the page with the reason" => [ -> { page.execute_script("const list = document.querySelector('[data-controller=section-autosave]'); if (list) list.dataset.sectionAutosaveTokenValue = 'stale'") }, -> {}, -> { page.has_css?("#flash", text: "This page was open too long. Check your changes and save again.", wait: 5) } ],
    "500 from the server" => [ -> { SlowNetwork.set(page, match: "/sections/", status: 500) }, -> {}, not_saved ]
  }

  failed_saves.each do |name, (break_it, mend_it, says)|
    open_group(page, group_id, KEYS)
    break_it.call
    click(page, "making")
    shown = says.call
    reverted = page.has_css?("#section_making:checked", wait: 0)
    page.save_screenshot("#{OUT}/failed-#{name.gsub(/\W+/, '-')}.png")
    db = db_keys(group_id)
    mend_it.call
    ok = shown && reverted && db == KEYS.sort
    failures += 1 unless ok
    log("failed save, #{name}: message shown=#{shown} box back to ticked=#{reverted} db=#{db.join(',')} #{ok ? 'AGREE' : 'MISMATCH'}")
  end

  other_tab = Capybara::Session.new(:selenium_chrome_headless)
  other_tab.config.app_host = ENV.fetch("VERIFY_URL")
  LibrarySetup.sign_in(other_tab)

  2.times do |round|
    open_group(page, group_id, KEYS)
    page.driver.browser.manage.delete_all_cookies
    click(page, "making")
    told = page.has_current_path?("/sign_in", wait: 5) && page.has_text?("You were signed out. Sign in again to carry on.")
    page.save_screenshot("#{OUT}/left-expired-session-#{round}.png")
    db = db_keys(group_id)
    LibrarySetup.sign_in(page)
    ok = told && db == KEYS.sort
    failures += 1 unless ok
    log("expired session (run #{round + 1}): on #{page.current_path} told signed out=#{told} db=#{db.join(',')} #{ok ? 'AGREE' : 'MISMATCH'}")

    removed = LibrarySetup.group(page, LibrarySetup.peter_pan_shelf(page), "Removed in another tab #{round}")
    page.visit("/reading_groups/#{removed}")
    page.assert_selector("input#section_play")
    other_tab.visit("/reading_groups/#{removed}")
    other_tab.accept_confirm { other_tab.click_button("Remove group") }
    other_tab.assert_text("is removed.")
    click(page, "play")
    told = page.has_current_path?("/", wait: 5) && page.has_text?("That reading group has been removed.")
    stuck = page.has_css?(MESSAGE, wait: 0)
    page.save_screenshot("#{OUT}/left-removed-group-#{round}.png")
    ok = told && !stuck
    failures += 1 unless ok
    log("tick on a group removed in another tab (run #{round + 1}): on #{page.current_path} told removed=#{told} not-saved message=#{stuck} #{ok ? 'AGREE' : 'MISMATCH'}")
  end
  other_tab.quit

  page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 500, height: 700, deviceScaleFactor: 1, mobile: false)
  open_group(page, group_id, KEYS)
  page.execute_script("document.getElementById('section_play').scrollIntoView({block: 'center'})")
  sleep 0.3
  before_y = page.evaluate_script("Math.round(window.scrollY)")
  click(page, "play", "making", "play")
  sleep 2
  after_y = page.evaluate_script("Math.round(window.scrollY)")
  kept = (before_y - after_y).abs <= 2
  agree = screen_keys(page) == db_keys(group_id)
  failures += 1 unless kept && agree
  log("scroll after quick ticks: scrollY #{before_y} -> #{after_y} #{kept ? 'kept' : 'JUMPED'}, screen and db #{agree ? 'AGREE' : 'MISMATCH'}")
  page.save_screenshot("#{OUT}/scroll-kept.png")
ensure
  page.quit
end

log(failures.zero? ? "AUTOSAVE PASS" : "AUTOSAVE FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
