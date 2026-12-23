require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

sub = ARGV.fetch(0, "making-a-pack")
out = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
FileUtils.mkdir_p(out)
File.write(File.join(out, "results.txt"), "")

Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = Integer(ENV.fetch("PACK_WAIT_SECONDS", 90))

def q(sql) = LibrarySetup.q(sql)

def log(out, line)
  puts line
  File.open(File.join(out, "results.txt"), "a") { |file| file.puts(line) }
end

def check(out, label, condition)
  log(out, "#{condition ? "ok  " : "FAIL"} #{label}")
  raise "FAILED: #{label}" unless condition
end

def shot(page, out, name)
  page.save_screenshot(File.join(out, "#{name}.png"))
  File.write(File.join(out, "#{name}.txt"), page.text)
end

def counts
  q("select (select count(*) from chapter_packs), (select count(*) from pictures), (select count(*) from pack_sections), (select count(*) from sheets)")
end

page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")

LibrarySetup.sign_in(page)
shelf = LibrarySetup.peter_pan_shelf(page)
mia = LibrarySetup.group(page, shelf, "Bedtime with Mia")
leo = LibrarySetup.group(page, shelf, "Saturdays with Leo")
q("update reading_groups set age_range = '4_5', sections = '{before_reading,during_reading,after_reading,thinking_and_talking,making,play}' where id in (#{mia}, #{leo})")
chapter_id = q("select c.id from chapters c join books b on b.id = c.book_id join grown_up_books gb on gb.book_id = b.id where gb.id = #{shelf} and c.position = 1")

page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: false)
page.visit("/reading_groups/#{mia}")
row = "#chapter_#{chapter_id}"
check(out, "chapter 1 offers Make pack", page.has_css?("#{row} button", text: "Make pack"))
check(out, "the old 'not switched on' copy is gone", !page.has_text?("isn't switched on"))
shot(page, out, "1-before-375")

clicked = Process.clock_gettime(Process::CLOCK_MONOTONIC)
page.find("#{row} button", text: "Make pack").click
check(out, "a spinner row says Making your pack…", page.has_css?("#{row} [role=status]", text: "Making your pack…"))
check(out, "the button is gone while making", !page.has_css?("#{row} button"))
shot(page, out, "2-making-375")

check(out, "the row turns into Ready by itself, with no reload", page.has_css?("#{row}", text: "Ready"))
log(out, "ready #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - clicked).round(1)} s after the click")
check(out, "no spinner is left", !page.has_css?("#{row} [role=status]"))
shot(page, out, "3-ready-375")

pictures = q("select count(*) filter (where status = 'drawn'), count(*) filter (where status = 'refused'), count(*) from pictures")
drawn, refused, total = pictures.split("|").map(&:to_i)
check(out, "every picture is drawn or refused (#{drawn} drawn, #{refused} refused, #{total} in all)", total.positive? && drawn + refused == total)
check(out, "every section is finished", q("select count(*) from pack_sections").to_i.positive? && q("select count(*) from pack_sections where status not in ('written', 'refused')").to_i.zero?)
check(out, "one pack exists", q("select count(*) from chapter_packs").to_i == 1)
check(out, "the group page does not scroll sideways at 375 px", page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth"))

before = counts
page.visit("/reading_groups/#{leo}")
check(out, "a second 4 to 5 group sees chapter 1 ready at once", page.has_css?(row, text: "Ready", wait: 0))
check(out, "and it has no Make pack button", !page.has_css?("#{row} button"))
check(out, "nothing new was made for it", counts == before)
shot(page, out, "4-second-group-375")

page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 1280, height: 900, deviceScaleFactor: 1, mobile: false)
page.visit("/reading_groups/#{mia}")
shot(page, out, "5-ready-1280")

log(out, "MAKING-A-PACK PASS")
