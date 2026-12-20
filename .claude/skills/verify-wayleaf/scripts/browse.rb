# Run through browse.sh, which sets the VERIFY_* variables.
# Opens <path> in headless Chrome and saves page.png, page.txt and meta.txt to $VERIFY_EVIDENCE/<subdir>/.
# For multi-step flows, copy the session setup below and use Capybara's
# visit, click_on "Link text", fill_in "Label", with: "value" and assert_text.
require "capybara"
require "selenium-webdriver"
require "fileutils"
require "time"

path, sub, wait_for = ARGV
abort "usage: browse.sh <path> <evidence-subdir> [selector]" unless path && sub
out = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
FileUtils.mkdir_p(out)

Capybara.run_server = false
Capybara.app_host = ENV.fetch("VERIFY_URL")
Capybara.default_max_wait_time = 10
page = Capybara::Session.new(:selenium_chrome_headless) # selenium-manager fetches chromedriver on first use
begin
  page.current_window.resize_to(1280, 900)
  page.visit(path)
  page.assert_selector(wait_for || "body")
  page.save_screenshot(File.join(out, "page.png"))
  text = page.text
  meta = "url=#{page.current_url}\ntitle=#{page.title}\n"
  File.write(File.join(out, "page.txt"), text)
  File.write(File.join(out, "meta.txt"), "#{meta}at=#{Time.now.utc.iso8601}\n")
  puts meta, "body-text:", text
ensure
  page.quit
end
