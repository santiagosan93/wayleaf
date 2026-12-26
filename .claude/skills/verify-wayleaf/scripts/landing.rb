require "capybara"
require "selenium-webdriver"
require "fileutils"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ARGV.fetch(0, "landing"))
SERVER_LOG = File.join(ENV.fetch("VERIFY_DIR"), "server.log")
IMAGES = <<~JS
  const done = arguments[0]
  const images = [...document.querySelectorAll("main img")]
  images.forEach((image) => { image.loading = "eager" })
  Promise.allSettled(images.map((image) => image.decode())).then((loads) => done(images.filter((_, index) => loads[index].status === "rejected").map((image) => image.currentSrc)))
JS

FileUtils.mkdir_p(OUT)
File.write("#{OUT}/results.txt", "")
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 10

def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })
def sign_ins = File.read(SERVER_LOG).scan('Started POST "/auth/google_oauth2"').size

page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0
check = lambda do |label, passed|
  failures += 1 unless passed
  log("#{passed ? "ok  " : "FAIL"} #{label}")
end

begin
  [ 375, 1280 ].each do |width|
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)
    page.visit("/")
    check.call("a signed-out visitor sees the landing page at / (#{width} px)", page.has_css?("h1", text: "Read the book aloud") && page.current_path == "/")
    broken = page.evaluate_async_script(IMAGES)
    check.call("every picture loads (#{width} px) #{broken}", broken.empty?)
  end

  2.times do |button|
    before = sign_ins
    page.execute_script("const button = document.querySelectorAll('main form button')[arguments[0]]; button.click(); button.click()", button)
    check.call("sign-in button #{button + 1}, clicked twice, opens the library", page.has_css?("h1", text: "Your library") && page.current_path == "/")
    check.call("and sends one request", sign_ins - before == 1)

    page.click_button("Sign out")
    check.call("signing out lands on the sign-in page", page.has_text?("You're signed out."))
    page.first("header a").click
    check.call("whose logo leads back to the landing page", page.has_css?("h1", text: "Read the book aloud"))
  end

  page.within("header") { page.click_link("Sign in") }
  check.call("the header's Sign in link opens the sign-in page", page.has_text?("Welcome to Wayleaf") && page.current_path == "/sign_in")
ensure
  page.quit
end

log(failures.zero? ? "LANDING PASS" : "LANDING FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
