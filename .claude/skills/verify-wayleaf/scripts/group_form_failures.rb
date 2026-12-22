require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "slow_network"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ENV.fetch("EVIDENCE_SUBDIR", "group-form-failures"))
MESSAGE = "[data-submit-once-target=message]:not([hidden])"

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 10

def q(sql) = LibrarySetup.q(sql)
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

File.write("#{OUT}/results.txt", "")
page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)
  shelf = LibrarySetup.peter_pan_shelf(page)
  group = LibrarySetup.group(page, shelf, "Failing saves")

  failing = {
    "offline" => [ -> { SlowNetwork.offline(page, true) }, -> { SlowNetwork.offline(page, false) } ],
    "500 from the server" => [ -> { SlowNetwork.set(page, match: "/reading_groups", status: 500) }, -> { SlowNetwork.set(page, match: nil) } ]
  }

  { "edit form" => -> { page.visit("/reading_groups/#{group}/edit") }, "new-group form" => -> { page.visit("/grown_up_books/#{shelf}/reading_groups/new") } }.each do |form, open_form|
    failing.each do |name, (break_it, mend_it)|
      2.times do |round|
        open_form.call
        page.fill_in("Name this reading group", with: "Typed while #{name}")
        page.choose("8 to 10")
        button = page.find("[data-submit-once-target=button]")
        label = button.value
        before = q("select count(*) || ' groups, ' || string_agg(name, ',' order by id) from reading_groups where grown_up_book_id = #{shelf}")
        break_it.call
        button.click
        shown = page.has_css?(MESSAGE, wait: 10)
        restored = page.has_button?(label, disabled: false, wait: 5)
        kept = page.has_field?("Name this reading group", with: "Typed while #{name}", wait: 0) && page.has_checked_field?("8 to 10", visible: :all, wait: 0)
        page.save_screenshot("#{OUT}/#{form.tr(' ', '-')}-#{name.gsub(/\W+/, '-')}-#{round + 1}.png")
        mend_it.call
        after = q("select count(*) || ' groups, ' || string_agg(name, ',' order by id) from reading_groups where grown_up_book_id = #{shelf}")
        ok = shown && restored && kept && before == after
        failures += 1 unless ok
        log("#{form}, failed save #{name} (run #{round + 1}): message shown=#{shown} button back to #{label.inspect}=#{restored} typed kept=#{kept} db unchanged=#{before == after} #{ok ? 'PASS' : 'FAIL'}")
      end
    end
  end

  page.visit("/reading_groups/#{group}/edit")
  page.fill_in("Name this reading group", with: "Typed with a stale token")
  page.execute_script("document.querySelectorAll('input[name=authenticity_token]').forEach((input) => { input.value = 'stale' }); document.querySelector('meta[name=csrf-token]').content = 'stale'")
  page.click_button("Save changes")
  sleep 1
  log("edit form, 422 from a stale form token (accepted, recorded only): landed on #{page.current_path} with title #{page.title.inspect}, typed name kept=#{page.has_field?('Name this reading group', with: 'Typed with a stale token', wait: 0)}")

  page.visit("/reading_groups/#{group}/edit")
  page.fill_in("Name this reading group", with: "Typed before the session expired")
  page.driver.browser.manage.delete_all_cookies
  page.click_button("Save changes")
  page.assert_text("Sign in")
  log("edit form, expired session (accepted, recorded only): landed on #{page.current_path} with title #{page.title.inspect}; the typed name is not kept")
  LibrarySetup.sign_in(page)
ensure
  page.quit
end

log(failures.zero? ? "GROUP-FORM-FAILURES PASS" : "GROUP-FORM-FAILURES FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
