require "capybara"
require "selenium-webdriver"
require "fileutils"

sub = ARGV.fetch(0, "sign-in")
out = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
FileUtils.mkdir_p(out)

Capybara.run_server = false
Capybara.app_host = ENV.fetch("VERIFY_URL")
Capybara.default_max_wait_time = 10
page = Capybara::Session.new(:selenium_chrome_headless)
begin
  page.current_window.resize_to(1280, 900)
  page.visit("/settings")
  page.assert_current_path("/sign_in")
  page.assert_selector(:button, "Sign in with Google")
  page.save_screenshot(File.join(out, "sign-in.png"))
  page.click_button("Sign in with Google")
  page.assert_text("Your library")
  page.assert_text("Alex Rivera")
  page.save_screenshot(File.join(out, "library.png"))
  File.write(File.join(out, "library.txt"), page.text)
  puts "signed in at #{page.current_url}", page.text
ensure
  page.quit
end
