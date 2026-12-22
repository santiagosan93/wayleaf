require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

sub, label, *paths = ARGV
abort "usage: text_widths.sh <evidence-subdir> <label> [path ...]" unless sub && label
OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
WIDTHS = [ 375, 768, 1024, 1280 ]
MIN_TEXT_WIDTH = 120
MAX_HEADING_LINES = 4
SIGN_IN = ENV.fetch("SIGN_IN", "true") == "true"

MEASURE = <<~JS
  (() => {
    const box = (element) => element.getBoundingClientRect()
    const lineCount = (node) => {
      const range = document.createRange()
      range.selectNodeContents(node)
      return new Set([...range.getClientRects()].filter((r) => r.width > 0).map((r) => Math.round(r.top))).size
    }
    const name = (element) => `${element.tagName.toLowerCase()} "${element.textContent.trim().replace(/\\s+/g, " ").slice(0, 30)}"`
    const visible = (element) => element.checkVisibility() && !element.closest("noscript, [hidden], .sr-only, [data-cover]")
    const textNodes = (element) => [...element.childNodes].filter((node) => node.nodeType === Node.TEXT_NODE && node.textContent.trim())

    const headings = [...document.querySelectorAll("h1, h2")].filter(visible).map((heading) => {
      const lines = textNodes(heading).reduce((sum, node) => sum + lineCount(node), 0)
      return { name: name(heading), width: Math.round(box(heading).width), height: Math.round(box(heading).height), lines }
    })
    const squeezed = [...document.body.querySelectorAll("*")].filter(visible).flatMap((element) => {
      const nodes = textNodes(element)
      const width = Math.round(box(element).width)
      if (nodes.length === 0 || width >= #{MIN_TEXT_WIDTH}) return []
      const lines = Math.max(...nodes.map(lineCount))
      return lines > 1 || width === 0 ? [`${name(element)} ${width}px ${lines} lines`] : []
    })
    const client = document.documentElement.clientWidth
    const offscreen = [...document.querySelectorAll("a, button, input, select, textarea")].filter(visible)
      .filter((control) => box(control).right > client + 1 || box(control).left < -1).map(name)
    return { client, scroll: document.documentElement.scrollWidth, headings, squeezed, offscreen }
  })()
JS

FileUtils.mkdir_p(OUT)
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 15
results = File.join(OUT, "#{label}-results.txt")
File.write(results, "")
def log(file, line) = (puts line; File.open(file, "a") { |out| out.puts line })

page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0

begin
  if SIGN_IN
    LibrarySetup.sign_in(page)

    if paths.empty?
      shelf = LibrarySetup.peter_pan_shelf(page)
      long_shelf = LibrarySetup.long_book_shelf(page)
      long_group = LibrarySetup.group(page, long_shelf, "G" * 60)
      paths = [ "/", "/books/new", "/grown_up_books/#{shelf}", "/grown_up_books/#{long_shelf}",
        "/grown_up_books/#{long_shelf}/reading_groups/new", "/reading_groups/#{long_group}",
        "/reading_groups/#{long_group}/edit" ]
    end
  end

  WIDTHS.each do |width|
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)

    paths.each do |path|
      page.visit(path)
      page.assert_selector("body")
      found = page.evaluate_script(MEASURE)
      tall = found["headings"].select { |heading| heading["lines"] > MAX_HEADING_LINES || heading["width"] < MIN_TEXT_WIDTH }
      problems = []
      problems << "scroll #{found['scroll']} > client #{found['client']}" if found["scroll"] > found["client"]
      problems << "headings too narrow or tall #{tall.map { |h| "#{h['name']} #{h['width']}x#{h['height']} #{h['lines']} lines" }}" if tall.any?
      problems << "squeezed text #{found['squeezed'].first(5)}#{" and #{found['squeezed'].size - 5} more" if found['squeezed'].size > 5}" if found["squeezed"].any?
      problems << "off screen #{found['offscreen']}" if found["offscreen"].any?
      failures += 1 if problems.any?
      headings = found["headings"].map { |h| "#{h['name']} #{h['width']}x#{h['height']}/#{h['lines']}" }
      log(results, "width #{width} #{path} client=#{found['client']} scroll=#{found['scroll']} #{problems.empty? ? 'ok' : "FAIL #{problems.join('; ')}"}")
      log(results, "  headings #{headings.join(' | ')}")
      page.save_screenshot(File.join(OUT, "#{label}-#{width}-#{path.delete_prefix('/').tr('/', '-').then { |name| name.empty? ? 'root' : name }}.png"))
    end
  end
ensure
  page.quit
end

log(results, failures.zero? ? "TEXT-WIDTHS PASS" : "TEXT-WIDTHS FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
