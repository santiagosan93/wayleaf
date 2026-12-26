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

STEPS = [ "Reading the chapter", "Drawing the characters", "Planning the scenes", "Drawing pictures and writing activities" ]

def watch_steps(page, row)
  page.execute_script(<<~JS, "#{row} [aria-current=step] > span:last-child")
    const current = arguments[0]
    window.stepsSeen = []
    const note = () => {
      const label = document.querySelector(current)?.textContent.trim()
      if (label && window.stepsSeen.at(-1) !== label) window.stepsSeen.push(label)
    }
    new MutationObserver(note).observe(document.documentElement, { childList: true, subtree: true, attributes: true })
  JS
end

def looks(page, row)
  page.evaluate_script(<<~JS)
    [...document.querySelectorAll("#{row} ol li")].map((item) => {
      const mark = getComputedStyle(item.querySelector("[aria-hidden]"))
      return [getComputedStyle(item).backgroundColor, getComputedStyle(item).color, mark.borderTopWidth, mark.borderRadius === "0px" ? "square" : "round"].join(" / ")
    })
  JS
end

def fits(page)
  page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth")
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
chapter_at = ->(position) { q("select c.id from chapters c join books b on b.id = c.book_id join grown_up_books gb on gb.book_id = b.id where gb.id = #{shelf} and c.position = #{position}") }
chapter_id = chapter_at.call(1)
third = "#chapter_#{chapter_at.call(3)}"

page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: false)
page.visit("/reading_groups/#{mia}")
row = "#chapter_#{chapter_id}"
check(out, "chapter 1 offers Make pack", page.has_css?("#{row} button", text: "Make pack"))
check(out, "the old 'not switched on' copy is gone", page.has_no_text?("isn't switched on", wait: 0))
check(out, "the green box says how long a pack takes, in bold", page.has_css?("strong", exact_text: "A pack takes about 5 minutes to make. You can leave this page and come back."))
check(out, "chapter 3 is locked and says why", page.has_css?(third, text: "Locked") && page.has_css?(third, text: "Opens as earlier packs are made") && page.has_no_css?("#{third} button", wait: 0))
check(out, "the green box says two chapters are open at a time", page.has_text?("Two chapters are open at a time, and the next one opens once a pack is made."))
shot(page, out, "1-before-375")
watch_steps(page, row)

clicked = Process.clock_gettime(Process::CLOCK_MONOTONIC)
page.find("#{row} button", text: "Make pack").click
check(out, "a spinner row says Making your pack…", page.has_css?("#{row} [role=status]", text: "Making your pack…"))
check(out, "the button is gone while making", page.has_no_css?("#{row} button", wait: 0))
check(out, "four steps show under the row", page.has_css?("#{row} ol li", count: 4))
current, *later = looks(page, row)
check(out, "the current step is highlighted and the later ones look different from it (#{current} vs #{later.uniq.join(', ')})", later.uniq.size == 1 && current.split(" / ").zip(later.first.split(" / ")).first(3).all? { |mine, theirs| mine != theirs })
check(out, "the group page does not scroll sideways at 375 px while making", fits(page))
shot(page, out, "2-making-375")

check(out, "the row turns into Ready by itself, with no reload", page.has_css?("#{row}", text: "Ready"))
log(out, "ready #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - clicked).round(1)} s after the click")
check(out, "no spinner is left", page.has_no_css?("#{row} [role=status]"))
check(out, "no steps are left", page.has_no_css?("#{row} ol"))
seen = page.evaluate_script("window.stepsSeen")
check(out, "all four steps went by in order with no reload (saw #{seen.inspect})", seen == STEPS)
check(out, "chapter 3 offers Make pack by itself, with no reload", page.has_css?("#{third} button", text: "Make pack") && page.has_no_css?(third, text: "Locked", wait: 0))
check(out, "and the page is still the one that watched chapter 1", page.evaluate_script("window.stepsSeen.length") == STEPS.size)
shot(page, out, "3-ready-375")

pictures = q("select count(*) filter (where status = 'drawn'), count(*) filter (where status = 'refused'), count(*) from pictures")
drawn, refused, total = pictures.split("|").map(&:to_i)
check(out, "every picture is drawn or refused (#{drawn} drawn, #{refused} refused, #{total} in all)", total.positive? && drawn + refused == total)
check(out, "every section is finished", q("select count(*) from pack_sections").to_i.positive? && q("select count(*) from pack_sections where status not in ('written', 'refused')").to_i.zero?)
check(out, "one pack exists", q("select count(*) from chapter_packs").to_i == 1)
check(out, "the group page does not scroll sideways at 375 px", fits(page))

before = counts
page.visit("/reading_groups/#{leo}")
check(out, "a second 4 to 5 group sees chapter 1 ready at once", page.has_css?(row, text: "Ready", wait: 0))
check(out, "and it has no Make pack button", page.has_no_css?("#{row} button", wait: 0))
check(out, "nothing new was made for it", counts == before)
shot(page, out, "4-second-group-375")

page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 1280, height: 900, deviceScaleFactor: 1, mobile: false)
page.visit("/reading_groups/#{mia}")
shot(page, out, "5-ready-1280")

log(out, "MAKING-A-PACK PASS")
