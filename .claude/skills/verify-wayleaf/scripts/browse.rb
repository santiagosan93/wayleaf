#!/usr/bin/env ruby
# Drive the real app in headless Chrome like a user and save a screenshot + page text.
# Usage: bundle exec ruby .claude/skills/verify-wayleaf/scripts/browse.rb <path> <evidence-subdir> [css-selector-to-wait-for]
# e.g.   ... browse.rb / root-page body
# Writes: $VERIFY_EVIDENCE/<subdir>/{page.png,page.txt,meta.txt}. Exit 1 on any failure.
require "selenium-webdriver"
require "fileutils"
require "time"

base = ENV.fetch("VERIFY_URL", "http://127.0.0.1:#{ENV.fetch('VERIFY_PORT', '3101')}")
abort "refusing port 3000" if base.end_with?(":3000")
path, sub, wait_for = ARGV
abort "usage: browse.rb <path> <evidence-subdir> [selector]" unless path && sub
out = File.join(ENV.fetch("VERIFY_EVIDENCE", File.expand_path("../../../../tmp/verify-evidence", __dir__)), sub)
FileUtils.mkdir_p(out)

opts = Selenium::WebDriver::Chrome::Options.new
opts.add_argument("--headless=new")
opts.add_argument("--window-size=1280,900")
driver = Selenium::WebDriver.for(:chrome, options: opts) # selenium-manager fetches chromedriver on first use
begin
  driver.get(base + path)
  Selenium::WebDriver::Wait.new(timeout: 10).until { driver.find_element(css: wait_for || "body") }
  driver.save_screenshot(File.join(out, "page.png"))
  File.write(File.join(out, "page.txt"), driver.find_element(css: "body").text)
  File.write(File.join(out, "meta.txt"), "url=#{driver.current_url}\ntitle=#{driver.title}\nat=#{Time.now.utc.iso8601}\n")
  puts "url=#{driver.current_url}\ntitle=#{driver.title}\nbody-text:\n#{driver.find_element(css: 'body').text}"
ensure
  driver.quit
end
