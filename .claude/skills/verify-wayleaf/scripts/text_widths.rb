require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

sub, label, *paths = ARGV
abort "usage: text_widths.sh <evidence-subdir> <label> [path ...]" unless sub && label
OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
WIDTHS = [ 375, 768, 1024, 1280 ]
TOUCH_SCREENS = { 375 => 812, 430 => 932, 844 => 390 }
MIN_TOUCH_FONT = 16
MIN_TEXT_WIDTH = 120
MAX_HEADING_LINES = 6
SIGN_IN = ENV.fetch("SIGN_IN", "true") == "true"
FLASH_TITLE = "W" * 60
FLASH_BOOK = "wide-title-2.epub"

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
    const style = (element) => getComputedStyle(element)
    const clips = (element) => [style(element).overflowX, style(element).overflowY].some((overflow) => overflow === "hidden" || overflow === "clip")
    const ellipsized = (element) => style(element).webkitLineClamp !== "none" || style(element).textOverflow === "ellipsis"
    const clipper = (node) => {
      let element = node.parentElement
      while (element && element !== document.body && !clips(element)) element = element.parentElement
      return element === document.body ? null : element
    }
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT)
    const clipped = []
    while (walker.nextNode()) {
      const node = walker.currentNode
      const parent = node.parentElement
      if (!node.textContent.trim() || !parent.checkVisibility() || parent.closest("noscript, [hidden], .sr-only")) continue
      const holder = clipper(node)
      if (!holder || ellipsized(holder)) continue
      const edge = box(holder)
      const range = document.createRange()
      range.selectNodeContents(node)
      const cut = [...range.getClientRects()].filter((r) => r.width > 0)
        .some((r) => r.top < edge.top - 1 || r.bottom > edge.bottom + 1 || r.left < edge.left - 1 || r.right > edge.right + 1)
      if (cut) clipped.push(`${name(parent)} cut by ${name(holder)} ${holder.scrollWidth}x${holder.scrollHeight} in ${holder.clientWidth}x${holder.clientHeight}`)
    }
    const client = document.documentElement.clientWidth
    const offscreen = [...document.querySelectorAll("a, button, input, select, textarea")].filter(visible)
      .filter((control) => box(control).right > client + 1 || box(control).left < -1).map(name)
    const notText = ["checkbox", "radio", "file", "submit", "button", "reset"]
    const fields = [...document.querySelectorAll("input, select, textarea")].filter(visible).filter((field) => !notText.includes(field.type))
      .map((field) => ({ name: field.name, font: parseFloat(style(field).fontSize) }))
    return { client, scroll: document.documentElement.scrollWidth, headings, squeezed, offscreen, clipped, fields }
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
flashes = false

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
      flashes = true
      flash_book = File.join(ENV.fetch("BOOKS_DIR"), FLASH_BOOK)
      system("ruby", File.join(__dir__, "make_epub.rb"), flash_book, FLASH_TITLE, "A" * 60, "2", exception: true) unless File.exist?(flash_book)
    end
  end

  check = lambda do |width, where, min_font: 0|
    page.assert_selector("body")
    page.execute_script("document.querySelectorAll('details').forEach((details) => { details.open = true })")
    found = page.evaluate_script(MEASURE)
    heading = ->(h) { "#{h['name']} #{h['width']}x#{h['height']} #{h['lines']} lines" }
    tall = found["headings"].select { |h| h["lines"] > MAX_HEADING_LINES || h["width"] < MIN_TEXT_WIDTH }
    problems = []
    problems << "scroll #{found['scroll']} > client #{found['client']}" if found["scroll"] > found["client"]
    problems << "headings too narrow or tall #{tall.map(&heading)}" if tall.any?
    problems << "#{found['squeezed'].size} squeezed text, first #{found['squeezed'].first(5)}" if found["squeezed"].any?
    problems << "off screen #{found['offscreen']}" if found["offscreen"].any?
    problems << "#{found['clipped'].size} clipped text, first #{found['clipped'].first(5)}" if found["clipped"].any?
    small = found["fields"].select { |field| field["font"] < min_font }
    problems << "iPhone Safari zooms into text under #{min_font}px #{small}" if small.any?
    failures += 1 if problems.any?
    log(results, "width #{width} #{where} client=#{found['client']} scroll=#{found['scroll']} #{problems.empty? ? 'ok' : "FAIL #{problems.join('; ')}"}")
    log(results, "  headings #{found['headings'].map(&heading).join(' | ')}")
    log(results, "  text fields #{found['fields'].map { |field| "#{field['name']} #{field['font']}px" }.join(' | ')}") if found["fields"].any?
    page.save_screenshot(File.join(OUT, "#{label}-#{width}-#{where.delete_prefix('/').gsub(/\W+/, '-').then { |name| name.empty? ? 'root' : name }}.png"))
  end

  flash_shown = lambda do |width, where, text|
    return true if page.has_css?("[role=status]", text: text, wait: 10)

    failures += 1
    log(results, "width #{width} #{where} FAIL the flash #{text.inspect} never showed")
    false
  end

  WIDTHS.each do |width|
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: false)

    paths.each do |path|
      page.visit(path)
      check.call(width, path)
    end
    next unless flashes

    group_name = "W" * 60
    page.visit("/grown_up_books/#{long_shelf}/reading_groups/new")
    page.fill_in("Name this reading group", with: group_name)
    page.choose("4 to 5")
    page.click_button("Create reading group")
    check.call(width, "flash after creating a group") if flash_shown.call(width, "flash after creating a group", "#{group_name} is ready")

    removed_group = page.current_path
    page.accept_confirm { page.click_button("Remove group") }
    check.call(width, "flash after removing a group") if flash_shown.call(width, "flash after removing a group", "#{group_name} is removed")

    page.visit(removed_group)
    check.call(width, "flash for a removed group") if flash_shown.call(width, "flash for a removed group", "That reading group has been removed.")

    LibrarySetup.upload(page, FLASH_BOOK, FLASH_TITLE)
    removed_shelf = LibrarySetup.q("select gb.id from grown_up_books gb join books b on b.id = gb.book_id where b.title = '#{FLASH_TITLE}'")
    page.visit("/grown_up_books/#{removed_shelf}")
    page.accept_confirm { page.click_button("Remove book") }
    check.call(width, "flash after removing a book") if flash_shown.call(width, "flash after removing a book", "#{FLASH_TITLE} is out of your library.")

    page.visit("/grown_up_books/#{removed_shelf}")
    check.call(width, "flash for a removed book") if flash_shown.call(width, "flash for a removed book", "That book is already out of your library.")
  end

  page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: true)

  TOUCH_SCREENS.each do |width, height|
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: true)

    paths.each do |path|
      page.visit(path)
      raise "touch emulation is off" unless page.evaluate_script("matchMedia('(pointer: coarse)').matches")

      check.call(width, "touch #{path}", min_font: MIN_TOUCH_FONT)
    end
  end
ensure
  page.quit
end

log(results, failures.zero? ? "TEXT-WIDTHS PASS" : "TEXT-WIDTHS FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
