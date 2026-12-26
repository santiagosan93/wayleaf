require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"
require_relative "slow_network"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ARGV.fetch(0, "locked-chapters"))
FileUtils.mkdir_p(OUT)
File.write(File.join(OUT, "results.txt"), "")

Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 90

def q(sql) = LibrarySetup.q(sql)

def log(line) = (puts line; File.open(File.join(OUT, "results.txt"), "a") { |file| file.puts(line) })

def check(label, condition)
  log("#{condition ? "ok  " : "FAIL"} #{label}")
  raise "FAILED: #{label}" unless condition
end

def browser(url)
  page = Capybara::Session.new(:selenium_chrome_headless)
  page.config.app_host = url
  page
end

def width(page, pixels)
  page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: pixels, height: 1400, deviceScaleFactor: 1, mobile: false)
end

def shots(page, name)
  [ 375, 1280 ].each do |pixels|
    width(page, pixels)
    check("#{name} has no sideways scroll at #{pixels} px", page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth"))
    page.save_screenshot(File.join(OUT, "#{name}-#{pixels}.png"))
  end
end

def watch(page)
  page.execute_script("window.neverReloaded = true")
end

def watched(page)
  page.evaluate_script("window.neverReloaded === true")
end

def cable(page, action)
  page.evaluate_async_script(<<~JS, action)
    const [action, done] = arguments
    import("@hotwired/turbo-rails").then(({ cable }) => cable.getConsumer()).then((consumer) => { consumer[action](); done(true) })
  JS
end

alex = browser(ENV.fetch("VERIFY_URL"))
sam = browser(ENV.fetch("VERIFY_URL_SECOND"))

begin
  LibrarySetup.sign_in(alex)
  shelf = LibrarySetup.peter_pan_shelf(alex)
  mia = LibrarySetup.group(alex, shelf, "Bedtime with Mia")
  book = q("select book_id from grown_up_books where id = #{shelf}")
  chapter = ->(position) { q("select id from chapters where book_id = #{book} and position = #{position}") }
  row = ->(position) { "#chapter_#{chapter.call(position)}" }

  LibrarySetup.sign_in(sam)
  sams_shelf = LibrarySetup.shelf_sql(16, uid: "fake-google-uid-second")
  if q(sams_shelf).empty?
    sam.visit("/books/new?q=Peter+Pan")
    sam.click_button("Add to my library")
    sam.assert_text("is in your library.")
  end
  theirs = LibrarySetup.group(sam, q(sams_shelf), "Saturdays with Sam")
  check("the book starts with no made pack", q("select count(*) from chapter_packs where made_at is not null") == "0")

  alex.visit("/reading_groups/#{mia}")
  sam.visit("/reading_groups/#{theirs}")
  [ [ "Alex", alex ], [ "Sam", sam ] ].each do |name, page|
    check("#{name}: chapters 1 and 2 offer Make pack", [ 1, 2 ].all? { |position| page.has_css?("#{row.call(position)} button", text: "Make pack") })
    check("#{name}: chapter 3 is locked and says why", page.has_css?(row.call(3), text: "Locked") && page.has_css?(row.call(3), text: "Opens as earlier packs are made") && page.has_no_css?("#{row.call(3)} button", wait: 0))
    check("#{name}: the green box says two chapters are open at a time", page.has_text?("Two chapters are open at a time, and the next one opens once a pack is made."))
    check("#{name}: 17 rows, 15 of them locked", page.all("li[id^='chapter_']").size == 17 && page.all("li[id^='chapter_'] p", text: "Locked").size == 15)
  end
  shots(alex, "1-before")

  status = alex.evaluate_async_script(<<~JS, "/reading_groups/#{mia}/chapters/#{chapter.call(3)}/pack")
    const [path, done] = arguments
    const token = document.querySelector("meta[name=csrf-token]").content
    fetch(path, { method: "POST", headers: { "X-CSRF-Token": token }, redirect: "manual" }).then((response) => done(response.type))
  JS
  check("a crafted POST to locked chapter 3 is redirected", status == "opaqueredirect")
  check("and writes no pack and queues no job", q("select count(*) || ':' || (select count(*) from solid_queue_jobs where class_name = 'MakePackJob') from chapter_packs") == "0:0")
  alex.visit("/reading_groups/#{mia}")
  check("and the page says the chapter is locked", alex.has_css?("#flash", text: "is locked. It opens as earlier packs are made."))
  shots(alex, "2-crafted-post")

  width(alex, 1280)
  width(sam, 1280)
  watch(alex)
  watch(sam)
  alex.find("#{row.call(1)} button", text: "Make pack").click
  check("Alex sees the spinner", alex.has_css?("#{row.call(1)} [role=status]", text: "Making your pack…"))
  check("Sam's chapter 3 is still locked while chapter 1 is made", sam.has_css?(row.call(3), text: "Locked", wait: 0))
  [ [ "Alex", alex ], [ "Sam", sam ] ].each do |name, page|
    check("#{name}: chapter 3 offers Make pack with no reload", page.has_css?("#{row.call(3)} button", text: "Make pack") && watched(page))
    check("#{name}: chapter 1 is ready with no reload", page.has_css?(row.call(1), text: "Ready") && watched(page))
    check("#{name}: chapter 4 is still locked", page.has_css?(row.call(4), text: "Locked", wait: 0))
  end
  shots(alex, "3-after-chapter-1-alex")
  shots(sam, "3-after-chapter-1-sam")
  check("one pack is made", q("select count(*) from chapter_packs where made_at is not null") == "1")

  sam.find("#{row.call(3)} button", text: "Make pack").click
  check("the button that arrived live works for Sam", sam.has_css?("#{row.call(3)} [role=status]", text: "Making your pack…") && sam.has_no_text?("This page was open too long", wait: 0))
  check("chapter 3 turns ready on both pages", [ alex, sam ].all? { |page| page.has_css?(row.call(3), text: "Ready") })
  check("and chapter 4 opens on both", [ alex, sam ].all? { |page| page.has_css?("#{row.call(4)} button", text: "Make pack") })

  watch(alex)
  cable(alex, "disconnect")
  check("Alex's live connection drops", alex.has_no_css?("turbo-cable-stream-source[connected]", visible: :all))
  sam.find("#{row.call(2)} button", text: "Make pack").click
  check("chapter 5 opens for Sam while Alex is away", sam.has_css?("#{row.call(5)} button", text: "Make pack"))
  check("Alex's page missed it", alex.has_css?("#{row.call(2)} button", text: "Make pack", wait: 0) && alex.has_css?(row.call(5), text: "Locked", wait: 0))
  cable(alex, "connect")
  check("on reconnecting, Alex's page catches up by itself", alex.has_css?(row.call(2), text: "Ready") && alex.has_css?("#{row.call(5)} button", text: "Make pack"))
  check("without a full reload", watched(alex))

  SlowNetwork.install(alex)
  SlowNetwork.set(alex, match: "/sections/", hold: [ 0 ])
  alex.uncheck("section_play")
  check("a section save is held", SlowNetwork.wait_for_log(alex, /#0 PATCH .* held/))
  alex.execute_script("window.refreshed = false; document.addEventListener('turbo:load', () => window.refreshed = true)")
  cable(alex, "disconnect")
  alex.assert_no_selector("turbo-cable-stream-source[connected]", visible: :all)
  cable(alex, "connect")
  check("a reconnect during that save refreshes the page", alex.document.synchronize { alex.evaluate_script("window.refreshed") || raise(Capybara::ElementNotFound) })
  check("and leaves the box as it was clicked", alex.has_unchecked_field?("section_play", wait: 0))
  SlowNetwork.release(alex, 0)
  check("which the database then matches", alex.document.synchronize { q("select 'play' = any(sections) from reading_groups where id = #{mia}") == "f" || raise(Capybara::ElementNotFound) })
  check("and the box still matches", alex.has_unchecked_field?("section_play", wait: 0))
  SlowNetwork.set(alex, match: nil)
  alex.check("section_play")
  shots(alex, "4-after-reconnect")

  visits = "document.addEventListener('turbo:visit', () => { window.visits = (window.visits || 0) + 1 })"
  alex.execute_script(visits)
  alex.find("#{row.call(4)} button", text: "Make pack").click
  check("chapter 4 turns ready", alex.has_css?(row.call(4), text: "Ready"))
  check("making it caused one visit, the redirect, and no catch-up refresh (saw #{alex.evaluate_script("window.visits")})", alex.evaluate_script("window.visits") == 1)

  log("LOCKED-CHAPTERS PASS")
ensure
  alex.quit
  sam.quit
end
