require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

out = File.join(ENV.fetch("VERIFY_EVIDENCE"), ARGV.fetch(0, "add-peter-pan"))
FileUtils.mkdir_p(out)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 20

page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
begin
  LibrarySetup.sign_in(page)
  page.assert_text("Alex Rivera")
  page.visit("/books/new")
  page.attach_file("book_file", File.join(ENV.fetch("BOOKS_DIR"), "gutenberg-16-peter-pan.epub"), make_visible: true)
  page.assert_text("Check the chapters of Peter Pan")
  ids = page.evaluate_script(<<~JS)
    Array.from(document.querySelectorAll("li[id^='chapter_']")).filter((item) => !/^Chapter [IVXL]+\\./.test(item.querySelector("p.font-medium").textContent.trim())).map((item) => item.id)
  JS
  ids.each { |id| page.within("##{id}") { page.check("remove_#{id}") } }
  page.click_button("Approve chapter list")
  page.assert_text("Peter Pan is in your library.")
  page.save_screenshot(File.join(out, "library.png"))
  puts "ADD-PETER-PAN PASS (removed #{ids.size} entries)"
ensure
  page.quit
end
