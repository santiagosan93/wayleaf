require "capybara"
require "selenium-webdriver"
require "fileutils"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "pr3-autosave-race"))
DB = ENV.fetch("DATABASE_URL")
KEYS = %w[ before_reading during_reading after_reading thinking_and_talking making play ]

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 15

def q(sql) = `psql "#{DB}" -Atc "#{sql}"`.strip
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

def screen_keys(page)
  page.all("input[name=on][type=checkbox]:checked", minimum: 0).map { |box| box[:id].delete_prefix("section_") }
end

def db_keys(group_id)
  q("select array_to_string(sections, ',') from reading_groups where id = #{group_id}").split(",")
end

def click_script(steps)
  calls = steps.map { |key, delay| "setTimeout(() => document.getElementById('section_#{key}').click(), #{delay})" }
  calls.join(";")
end

File.write("#{OUT}/results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0
group_id = q("select id from reading_groups where name = 'Bedtime with Mia' order by id limit 1")

begin
  page.visit("/sign_in")
  page.click_button("Sign in with Google")
  page.assert_text("Your library")

  scenarios = {
    "untick Making then Play 30ms later" => [ [ "making", 0 ], [ "play", 30 ] ],
    "untick Making then Play 0ms later" => [ [ "making", 0 ], [ "play", 0 ] ],
    "same box twice, 20ms apart" => [ [ "making", 0 ], [ "making", 20 ] ],
    "same box three times, 15ms apart" => [ [ "play", 0 ], [ "play", 15 ], [ "play", 30 ] ],
    "same box twice, then another" => [ [ "making", 0 ], [ "making", 10 ], [ "play", 20 ] ],
    "all six, 10ms apart" => KEYS.each_with_index.map { |key, index| [ key, index * 10 ] },
    "all six twice, 7ms apart" => (KEYS + KEYS).each_with_index.map { |key, index| [ key, index * 7 ] }
  }

  scenarios.each do |name, steps|
    2.times do |round|
      page.visit("/reading_groups/#{group_id}")
      page.assert_selector("input#section_play")
      start = db_keys(group_id)
      odd = steps.map(&:first).tally.select { |_, count| count.odd? }.keys
      expected = ((start - odd) + (odd - start)).sort
      page.execute_script(click_script(steps))
      sleep 3
      screen = screen_keys(page).sort
      db = db_keys(group_id).sort
      agree = screen == db && db == expected
      failures += 1 unless agree
      log("#{name} (run #{round + 1}): screen=#{screen.join(',')} db=#{db.join(',')} expected=#{expected.join(',')} #{agree ? 'AGREE' : 'MISMATCH'}")
      page.save_screenshot("#{OUT}/#{name.gsub(/\W+/, '-')}-#{round + 1}.png")
    end
  end

  page.visit("/reading_groups/#{group_id}")
  page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 500, height: 700, deviceScaleFactor: 1, mobile: false)
  page.visit("/reading_groups/#{group_id}")
  page.execute_script("document.getElementById('section_play').scrollIntoView({block: 'center'})")
  sleep 0.3
  before_y = page.evaluate_script("Math.round(window.scrollY)")
  page.execute_script(click_script([ [ "play", 0 ], [ "making", 20 ], [ "play", 40 ] ]))
  sleep 3
  after_y = page.evaluate_script("Math.round(window.scrollY)")
  kept = (before_y - after_y).abs <= 2
  agree = screen_keys(page).sort == db_keys(group_id).sort
  failures += 1 unless kept && agree
  log("scroll after quick ticks: scrollY #{before_y} -> #{after_y} #{kept ? 'kept' : 'JUMPED'}, screen and db #{agree ? 'AGREE' : 'MISMATCH'}")
  page.save_screenshot("#{OUT}/scroll-kept.png")

  page.visit("/reading_groups/#{group_id}")
  settled = screen_keys(page).sort == db_keys(group_id).sort
  failures += 1 unless settled
  log("fresh reload: screen and db #{settled ? 'AGREE' : 'MISMATCH'}")
ensure
  page.quit
end

log(failures.zero? ? "AUTOSAVE PASS" : "AUTOSAVE FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
