require "capybara"
require "selenium-webdriver"
require "fileutils"
require "tmpdir"
require "stringio"
require "pdf-reader"
require_relative "slow_network"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ARGV.fetch(0, "pack-preview"))
FileUtils.mkdir_p(OUT)
File.write(File.join(OUT, "results.txt"), "")
DOWNLOADS = Dir.mktmpdir("wayleaf-downloads")
NOT_SAVED = "[data-picture-autosave-target=message]:not([hidden])"

Capybara.threadsafe = true
Capybara.run_server = false
Capybara.enable_aria_label = true
Capybara.default_max_wait_time = Integer(ENV.fetch("PACK_WAIT_SECONDS", 90))

def q(sql) = LibrarySetup.q(sql)

def log(line)
  puts line
  File.open(File.join(OUT, "results.txt"), "a") { |file| file.puts(line) }
end

def check(label, condition)
  log("#{condition ? "ok  " : "FAIL"} #{label}")
  raise "FAILED: #{label}" unless condition
end

def eventually(seconds: 30)
  (seconds * 10).times do
    return true if yield

    sleep 0.1
  end
  false
end

def downloaded
  eventually { Dir[File.join(DOWNLOADS, "*.pdf")].any? } or raise "no PDF was downloaded"
  file = Dir[File.join(DOWNLOADS, "*.pdf")].first
  data = File.binread(file)
  FileUtils.mv(file, File.join(OUT, "#{@number = @number.to_i + 1}-#{File.basename(file)}"))
  reader = PDF::Reader.new(StringIO.new(data))

  {
    pictures: reader.pages.sum { |page| page.xobjects.values.count { |object| object.hash[:Subtype] == :Image } },
    size: reader.pages.first.attributes[:MediaBox].last(2).map(&:round),
    text: reader.pages.map(&:text).join(" ").gsub(/\s+/, "")
  }
end

def download(page)
  page.click_link("Download PDF")
  downloaded
end

def shot(page, name)
  page.save_screenshot(File.join(OUT, "#{name}.png"))
  File.write(File.join(OUT, "#{name}.txt"), page.text)
end

def left_out(group) = q("select string_agg(p.position::text, ',' order by p.position) from left_out_pictures c join pictures p on p.id = c.picture_id where c.reading_group_id = #{group}")

page = Capybara::Session.new(:selenium_chrome_headless)
page.config.app_host = ENV.fetch("VERIFY_URL")

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)
  page.driver.browser.execute_cdp("Browser.setDownloadBehavior", behavior: "allow", downloadPath: DOWNLOADS)
  shelf = LibrarySetup.peter_pan_shelf(page)
  group = LibrarySetup.group(page, shelf, "W" * 60)
  q("update reading_groups set age_range = '4_5', score_mode = 'team', sections = '{before_reading,during_reading,after_reading,thinking_and_talking,making,play}' where id = #{group}")
  q("update grown_ups set paper_size = 'a4'")
  q("delete from left_out_pictures where reading_group_id = #{group}")
  chapter = q("select c.id from chapters c join books b on b.id = c.book_id join grown_up_books gb on gb.book_id = b.id where gb.id = #{shelf} and c.position = 1")
  preview = "/reading_groups/#{group}/chapters/#{chapter}/pack"
  q("update pictures p set status = 'drawn', retry_token = null, retry_outcome = null where status = 'refused' and exists (select 1 from active_storage_attachments a where a.record_type = 'Picture' and a.record_id = p.id)")

  page.visit("/reading_groups/#{group}")
  row = "#chapter_#{chapter}"
  page.find("#{row} button", text: "Make pack").click if page.has_css?("#{row} button", text: "Make pack", wait: 2)
  check("chapter 1 is ready", page.has_css?(row, text: "Ready"))
  page.find("#{row} a", text: "Preview").click
  total = q("select count(*) from pictures p join chapter_packs k on k.id = p.chapter_pack_id where k.chapter_id = #{chapter}").to_i
  check("the preview shows #{total} pictures, each with a switch", total > 2 && page.has_css?("input[name='left_out[]']", count: total))
  shot(page, "1-preview")

  full = download(page)
  check("the PDF has every picture on A4 with the team paragraph", full[:pictures] == total && full[:size] == [ 595, 842 ] && full[:text].include?("Scoring:oneteam"))

  SlowNetwork.set(page, match: "/pictures/", hold: [ 0 ])
  page.execute_script("document.querySelector(\"input[aria-label='Leave out Picture 1']\").click(); Array.from(document.links).find((link) => link.textContent === 'Download PDF').click()")
  check("the save is held", SlowNetwork.wait_for_log(page, /#0 PATCH .* held/))
  check("no PDF comes while the save is in flight", !eventually(seconds: 2) { Dir[File.join(DOWNLOADS, "*.pdf")].any? })
  SlowNetwork.release(page, 0)
  after = downloaded
  check("a download clicked right after a toggle leaves that picture out", after[:pictures] == total - 1 && left_out(group) == "1")

  SlowNetwork.set(page, match: "/pictures/", hold: [ 0 ])
  page.execute_script("['Picture 2', 'Picture 3'].forEach((name) => document.querySelector(`input[aria-label='Leave out ${name}']`).click())")
  check("the first of two quick toggles is held", SlowNetwork.wait_for_log(page, /#0 PATCH .* held/))
  SlowNetwork.release(page, 0)
  check("both quick toggles reach the database", eventually { left_out(group) == "1,2,3" })
  page.visit(preview)
  check("and stay ticked after a reload", %w[ 1 2 3 ].all? { |number| page.has_checked_field?("Leave out Picture #{number}", wait: 0) })

  SlowNetwork.set(page, match: nil)
  SlowNetwork.offline(page, true)
  page.uncheck("Leave out Picture 2")
  check("a failed save says so", page.has_css?(NOT_SAVED))
  check("and puts the box back", page.has_checked_field?("Leave out Picture 2"))
  SlowNetwork.offline(page, false)
  check("and the database keeps the choice", left_out(group) == "1,2,3")

  page.visit("/settings")
  page.choose("US Letter")
  page.click_button("Save settings")
  page.assert_text("Saved.")
  q("update reading_groups set score_mode = 'everyone' where id = #{group}")
  page.visit(preview)
  page.uncheck("Leave out Picture 2")
  page.uncheck("Leave out Picture 3")
  letter = download(page)
  check("Letter, everyone for themselves and one picture left out", letter[:size] == [ 612, 792 ] && letter[:text].include?("everyoneforthemselves") && !letter[:text].include?("oneteam") && letter[:pictures] == total - 1)

  refused = q("select p.id from pictures p join chapter_packs k on k.id = p.chapter_pack_id where k.chapter_id = #{chapter} and p.position = 3")
  q("update pictures set status = 'refused', retry_token = null, retry_outcome = null where id = #{refused}")
  page.visit(preview)
  check("a refused picture offers to try again", page.has_css?("#picture_#{refused} button", text: "Try again"))
  shot(page, "2-refused")
  page.execute_script("const button = document.querySelector('#picture_#{refused} button'); button.click(); button.click()")
  check("the retried picture appears with no reload", page.has_css?("#picture_#{refused} img"))
  check("and is drawn", q("select status from pictures where id = #{refused}") == "drawn")
  queued = `psql "#{ENV.fetch("QUEUE_DATABASE_URL")}" -Atc "select count(*) from solid_queue_jobs where class_name = 'RetryPictureJob' and arguments like '%arguments%[#{refused},%'"`.strip
  check("a double click queued one retry job (#{queued})", queued == "1")
  page.check("Leave out Picture 3")
  check("its new switch saves", eventually { left_out(group).split(",").include?("3") })

  q("update pictures set status = 'refused' where id = #{refused}")
  page.visit(preview)
  shot(page, "3-before-widths")
  widths = [ File.join(__dir__, "text_widths.sh"), "#{File.basename(OUT)}/widths", "preview", preview, "/settings", "/reading_groups/#{group}" ]
  check("no page scrolls sideways or squeezes text at 375, 768, 1024 and 1280 px", system(*widths, out: File.join(OUT, "widths.out"), err: [ :child, :out ]))
  q("update pictures set status = 'drawn' where id = #{refused}")

  page.visit(preview)
  other = page.open_new_window
  page.within_window(other) do
    page.visit("/reading_groups/#{group}")
    page.accept_confirm { page.click_button("Remove group") }
    page.assert_text("is removed")
  end
  other.close
  page.check("Leave out Picture 2")
  check("a toggle after the group was removed lands on a page that says so", page.has_text?("That reading group has been removed."))
  shot(page, "4-removed")
  q("update grown_ups set paper_size = 'a4'")

  log("PACK-PREVIEW PASS")
ensure
  page.quit
  FileUtils.rm_rf(DOWNLOADS)
end
