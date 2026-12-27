require "rails_helper"

RSpec.describe "Reading groups" do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, title: "Peter Pan", gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ]) }

  def sign_in_as(grown_up)
    mock_google_sign_in(name: grown_up.name, email: grown_up.email)
    get "/auth/google_oauth2/callback"
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def set_section(group, key, on)
    patch reading_group_section_path(group, key), params: { on: on }
  end

  def form_fields(selector)
    page.css("#{selector} input").filter_map do |input|
      next if input["type"] == "submit"
      next if %w[ radio checkbox ].include?(input["type"]) && !input["checked"]

      [ input["name"], input["value"].to_s ]
    end
  end

  def submit_form(group, fields, typed = {})
    pairs = fields.reject { |name, _| typed.key?(name) } + typed_pairs(typed)
    patch reading_group_path(group), params: Rack::Utils.parse_nested_query(URI.encode_www_form(pairs))
  end

  def typed_pairs(typed)
    typed.flat_map do |name, values|
      Array(values).map { |value| [ name, value ] }
    end
  end

  def edit_form(group)
    get edit_reading_group_path(group)
    form_fields("form[action='#{reading_group_path(group)}']")
  end

  def sections_form(group)
    get reading_group_path(group)
    form_fields("form[data-controller='section-autosave']")
  end

  def create_group(shelf, **attributes)
    shelf.reading_groups.create!({ name: "Bedtime with Mia", age_range: "4_5" }.merge(attributes))
  end

  describe "the first visit, from an empty library" do
    it "goes from a book to a reading group to its chapters" do
      sign_in_as(alex)
      get root_path
      expect(response.body).to include("Your library is empty")

      shelf = alex.shelve!(book)
      get root_path
      expect(page.at_css("a[href='#{grown_up_book_path(shelf)}']")).to be_present

      get grown_up_book_path(shelf)
      expect(response.body).to include("No reading groups yet", "Make your first reading group")

      get new_grown_up_book_reading_group_path(shelf)
      expect(response.body).to include("Name this reading group", "4 to 5", "11 to 13", "Everyone for themselves", "One team")

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Bedtime with Mia", age_range: "4_5", score_mode: "everyone" } }
      group = ReadingGroup.find_by!(name: "Bedtime with Mia")
      expect(response).to redirect_to(reading_group_path(group))

      follow_redirect!
      expect(page.css("ol li").map { |item| item.at_css("span.text-right").text }).to eq(%w[ 1 2 3 ])
      expect(page.css("ol li").map { |item| item.at_css("p.font-medium").text.squish }).to eq([ "Chapter I Start here", "Chapter II", "Chapter III" ])
      expect(page.css("ol li p.truncate").map(&:text)).to all(eq("Once upon a time."))
      expect(response.body.scan("Start here").size).to eq(1)
      expect(page.css("ol li button").map { |button| button.text.squish }).to eq([ "Make pack" ] * 2)
      expect(page.css("ol li").last.text.squish).to include("Locked")
      expect(page.css("input[type=checkbox][name='reading_group[sections][]']").map { |box| box["id"] }).to eq(ActivitySection.keys.map { |key| "section_#{key}" })
      expect(page.css("input[type=checkbox][checked]").size).to eq(6)
    end
  end

  describe "two groups on one book" do
    before { sign_in_as(alex) }

    it "keeps each group's age range, score mode and sections apart" do
      shelf = alex.shelve!(book)
      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Bedtime with Mia", age_range: "4_5" } }
      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Saturdays with Leo", age_range: "8_10", score_mode: "team" } }
      mia = ReadingGroup.find_by!(name: "Bedtime with Mia")
      leo = ReadingGroup.find_by!(name: "Saturdays with Leo")

      %w[ during_reading after_reading thinking_and_talking play ].each { |key| set_section(mia, key, false) }

      expect(mia.reload.sections).to eq(%w[ before_reading making ])
      expect(leo.reload.sections).to eq(ActivitySection.keys)
      expect([ leo.age_range, leo.score_mode ]).to eq([ "8_10", "team" ])

      get grown_up_book_path(shelf)
      expect(page.css("li[id^=reading_group_]").map { |item| item.text.squish }).to eq([ "Bedtime with Mia Ages 4 to 5 Everyone for themselves", "Saturdays with Leo Ages 8 to 10 One team" ])
    end

    it "remembers unticking every section" do
      group = create_group(alex.shelve!(book))

      ActivitySection.keys.each { |key| set_section(group, key, false) }

      expect(response).to have_http_status(:no_content)
      expect(group.reload.sections).to eq([])
      get reading_group_path(group)
      expect(page.css("input[type=checkbox][checked]")).to be_empty
    end

    it "refreshes the group page in place so an auto-saved tick keeps the scroll, with a hint true at any width" do
      group = create_group(alex.shelve!(book))

      get reading_group_path(group)

      expect(page.at_css("meta[name='turbo-refresh-method']")["content"]).to eq("morph")
      expect(page.at_css("meta[name='turbo-refresh-scroll']")["content"]).to eq("preserve")
      expect(response.body).not_to include("on the right")

      set_section(group, "play", false)
      expect(flash[:notice]).to be_nil

      patch reading_group_path(group), params: { reading_group: { name: "Renamed", age_range: "4_5" } }
      expect(flash[:notice]).to eq("Saved.")
    end

    it "changes the age range and score mode, which show after reloading" do
      group = create_group(alex.shelve!(book))

      patch reading_group_path(group), params: { reading_group: { name: "Bedtime with Mia", age_range: "6_7", score_mode: "team" } }
      follow_redirect!

      expect(response.body).to include("Ages 6 to 7", "One team")
      expect(group.reload).to have_attributes(age_range: "6_7", score_mode: "team")
    end

    it "keeps another tab's rename when an edit form opened before it saves a different field" do
      group = create_group(alex.shelve!(book))
      tab_a = edit_form(group)
      tab_b = edit_form(group)

      submit_form(group, tab_a, "reading_group[name]" => "Bedtime with Mia and Leo")
      submit_form(group, tab_b, "reading_group[age_range]" => "8_10")

      expect(response).to redirect_to(reading_group_path(group))
      expect(flash[:notice]).to eq("Saved.")
      expect(group.reload).to have_attributes(name: "Bedtime with Mia and Leo", age_range: "8_10")
    end

    it "refuses a save that changes what another tab changed, shows both changes, and saving again keeps the other tab's other change" do
      group = create_group(alex.shelve!(book))
      tab_a = edit_form(group)
      tab_b = edit_form(group)

      submit_form(group, tab_a, "reading_group[name]" => "Bedtime with Mia and Leo", "reading_group[age_range]" => "6_7")
      follow_redirect!
      submit_form(group, tab_b, "reading_group[name]" => "Mia's group")

      expect(response).to have_http_status(:conflict)
      expect(response.body).to include("This group was changed somewhere else while you were editing, so nothing was saved.")
      expect(page.at_css("input[name='reading_group[name]']")["value"]).to eq("Mia's group")
      expect(page.at_css("input[name='reading_group[age_range]'][checked]")["value"]).to eq("6_7")
      expect(group.reload).to have_attributes(name: "Bedtime with Mia and Leo", age_range: "6_7")

      submit_form(group, form_fields("form[action='#{reading_group_path(group)}']"))

      expect(response).to redirect_to(reading_group_path(group))
      expect(group.reload).to have_attributes(name: "Mia's group", age_range: "6_7")
    end

    it "keeps an open edit form saveable after a section tick in another tab" do
      group = create_group(alex.shelve!(book))
      tab = edit_form(group)

      set_section(group, "play", false)
      submit_form(group, tab, "reading_group[age_range]" => "8_10")

      expect(response).to redirect_to(reading_group_path(group))
      expect(group.reload).to have_attributes(age_range: "8_10", sections: ActivitySection.keys - %w[ play ])
    end

    it "makes one group when the same create request is sent twice" do
      shelf = alex.shelve!(book)
      get new_grown_up_book_reading_group_path(shelf)
      fields = form_fields("form[action='#{grown_up_book_reading_groups_path(shelf)}']") + [ [ "reading_group[name]", "Bedtime with Mia" ], [ "reading_group[age_range]", "4_5" ] ]
      replay = -> { post grown_up_book_reading_groups_path(shelf), params: Rack::Utils.parse_nested_query(URI.encode_www_form(fields)) }

      replay.call
      first = response.location
      replay.call

      expect(response.location).to eq(first)
      expect(shelf.reading_groups.count).to eq(1)

      get new_grown_up_book_reading_group_path(shelf)
      post grown_up_book_reading_groups_path(shelf), params: Rack::Utils.parse_nested_query(URI.encode_www_form(form_fields("form[action='#{grown_up_book_reading_groups_path(shelf)}']") + [ [ "reading_group[name]", "Saturdays with Leo" ], [ "reading_group[age_range]", "8_10" ] ]))

      expect(shelf.reading_groups.count).to eq(2)
    end

    it "makes a second group when a form reopened with Back is sent again with other choices, and makes it once" do
      shelf = alex.shelve!(book)
      get new_grown_up_book_reading_group_path(shelf)
      rendered = form_fields("form[action='#{grown_up_book_reading_groups_path(shelf)}']")
      send_form = ->(name, age_range) { post grown_up_book_reading_groups_path(shelf), params: Rack::Utils.parse_nested_query(URI.encode_www_form(rendered + [ [ "reading_group[name]", name ], [ "reading_group[age_range]", age_range ] ])) }

      send_form.call("Bedtime with Mia", "4_5")
      first = response.location
      send_form.call("Saturdays with Leo", "8_10")
      second = response.location
      send_form.call("Saturdays with Leo", "8_10")

      expect(second).not_to eq(first)
      expect(response.location).to eq(second)
      expect(shelf.reading_groups.pluck(:name, :age_range)).to contain_exactly([ "Bedtime with Mia", "4_5" ], [ "Saturdays with Leo", "8_10" ])
    end

    it "shows the form again with the reason when the group is not valid" do
      shelf = alex.shelve!(book)

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "", age_range: "4_5" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Name can&#39;t be blank")
      expect(ReadingGroup.count).to eq(0)
    end

    it "asks for an age range in plain words" do
      shelf = alex.shelve!(book)

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "No age" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Choose an age range.")
      expect(response.body).not_to include("not included in the list")
    end

    it "saves sections in the fixed order whatever order they are ticked in" do
      group = create_group(alex.shelve!(book), sections: [])

      %w[ play before_reading making ].each { |key| set_section(group, key, true) }

      expect(group.reload.sections).to eq(%w[ before_reading making play ])
    end

    it "answers a tick from the page with no content, so nothing re-renders over a newer tick" do
      group = create_group(alex.shelve!(book))

      patch reading_group_section_path(group, "play"), params: { on: false }, headers: { "Accept" => "*/*" }

      expect(response).to have_http_status(:no_content)
      expect(group.reload.sections).not_to include("play")
    end

    it "puts every section in one list that autosaves through one queue and says when a save fails" do
      group = create_group(alex.shelve!(book))

      get reading_group_path(group)

      list = page.at_css("form[data-controller='section-autosave']")
      expect(list["action"]).to eq(reading_group_path(group))
      expect(list["data-section-autosave-token-value"]).to be_present
      expect(list.css("input[type=checkbox]").map { |box| [ box["value"], box["data-section-autosave-target"], box["data-action"], box["data-section-autosave-url-param"] ] }).to eq(ActivitySection.keys.map { |key| [ key, "box", "change->section-autosave#queue", reading_group_section_path(group, key) ] })
      expect(list.at_css("[data-section-autosave-target=message]")).to have_attributes(text: "Not saved, try again.")
      expect(list.at_css("[data-section-autosave-target=message]").key?("hidden")).to be(true)
      expect(list.css("noscript input[type=submit]").map { |button| button["value"] }).to eq([ "Save choices" ])
    end

    it "saves every section at once from the no-JavaScript button" do
      group = create_group(alex.shelve!(book))

      patch reading_group_path(group), params: { reading_group: { sections: [ "", "play", "making" ] } }

      expect(response).to redirect_to(reading_group_path(group))
      expect(group.reload.sections).to eq(%w[ making play ])

      patch reading_group_path(group), params: { reading_group: { sections: [ "" ] } }

      expect(group.reload.sections).to eq([])
    end

    it "keeps another tab's section choices when the no-JavaScript form was opened before they were saved" do
      group = create_group(alex.shelve!(book))
      tab_a = sections_form(group)
      tab_b = sections_form(group)

      submit_form(group, tab_a, "reading_group[sections][]" => [ "" ] + ActivitySection.keys - %w[ play ])
      set_section(group, "before_reading", false)
      submit_form(group, tab_b, "reading_group[sections][]" => [ "" ] + ActivitySection.keys - %w[ making ])

      expect(response).to redirect_to(reading_group_path(group))
      expect(group.reload.sections).to eq(ActivitySection.keys - %w[ before_reading making play ])
    end

    it "keeps another grown-up's group out of reach" do
      group = create_group(alex.shelve!(book))
      sign_in_as(create_grown_up(name: "Bo", email: "bo@example.com"))

      set_section(group, "play", false)

      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")
      expect(group.reload.sections).to include("play")
    end

    it "refuses an age range, score mode or section outside the lists" do
      shelf = alex.shelve!(book)
      group = create_group(shelf)

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Odd", age_range: "2_3" } }
      expect(response).to have_http_status(:unprocessable_entity)

      patch reading_group_path(group), params: { reading_group: { score_mode: "boss_fight" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Score mode isn&#39;t one of the two choices")

      set_section(group, "homework", true)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(group.reload).to have_attributes(age_range: "4_5", score_mode: "everyone", sections: ActivitySection.keys)
    end

    it "removes a group and returns to the book" do
      shelf = alex.shelve!(book)
      group = create_group(shelf)

      delete reading_group_path(group)

      expect(response).to redirect_to(grown_up_book_path(shelf))
      expect(ReadingGroup.exists?(group.id)).to be(false)
    end

    it "tells a tab opened before the group was removed that it is gone, whether it removes, saves or opens it" do
      shelf = alex.shelve!(book)
      group = create_group(shelf)
      group.destroy!

      delete reading_group_path(group)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")

      patch reading_group_path(group), params: { reading_group: { name: "Renamed", age_range: "8_10" } }
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")

      get edit_reading_group_path(group)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")
      expect(ReadingGroup.count).to eq(0)
    end

    it "sends a tick on a group removed in another tab, or under a removed book, to the library with a notice" do
      shelf = alex.shelve!(book)
      removed = create_group(shelf)
      under_book = create_group(shelf, name: "Saturdays with Leo")
      removed.destroy!

      set_section(removed, "play", false)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")

      shelf.remove!
      set_section(under_book, "play", false)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That reading group has been removed.")
    end

    it "tells a tab opened before the book was removed that the book is gone instead of making a group" do
      shelf = alex.shelve!(book)
      shelf.remove!

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Too late", age_range: "4_5" } }
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That book is already out of your library.")

      get grown_up_book_path(shelf)
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("That book is already out of your library.")
      expect(ReadingGroup.count).to eq(0)
    end

    it "sends an unapproved book to its chapter check instead of making groups" do
      unapproved = create_book(uploader: alex, title: "Fresh upload", approved: false)
      shelf = alex.shelve!(unapproved)

      get grown_up_book_path(shelf)
      expect(response).to redirect_to(book_chapters_path(unapproved))

      get new_grown_up_book_reading_group_path(shelf)
      expect(response).to redirect_to(book_chapters_path(unapproved))

      post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Too soon", age_range: "4_5" } }
      expect(response).to redirect_to(book_chapters_path(unapproved))
      expect(ReadingGroup.count).to eq(0)
    end
  end

  describe "a tab whose session ended" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "says it was signed out when it ticks a section or saves a form, instead of failing on its stale token" do
      group = create_group(alex.shelve!(book))

      set_section(group, "play", false)
      expect(response).to redirect_to(sign_in_path)
      get reading_group_path(group)
      follow_redirect!
      expect(response.body).to include("You were signed out. Sign in again to carry on.")

      patch reading_group_path(group), params: { reading_group: { name: "Typed before" } }
      follow_redirect!
      expect(response.body).to include("You were signed out. Sign in again to carry on.")
      expect(group.reload).to have_attributes(name: "Bedtime with Mia", sections: ActivitySection.keys)
    end

    it "says nothing about signing out to a visitor who opens a page" do
      get new_book_path
      follow_redirect!

      expect(response.body).not_to include("You were signed out")
    end
  end

  describe "another grown-up" do
    let(:sam) { create_grown_up(name: "Sam Lee", email: "sam@example.com") }
    let!(:shelf) { alex.shelve!(book) }
    let!(:group) { create_group(shelf) }

    before { sign_in_as(sam) }

    it "cannot see, edit, change or remove your book page, groups or book, and is told they are not in their library" do
      book_gone = "That book is already out of your library."
      group_gone = "That reading group has been removed."

      [
        [ -> { get grown_up_book_path(shelf) }, book_gone ],
        [ -> { get new_grown_up_book_reading_group_path(shelf) }, book_gone ],
        [ -> { post grown_up_book_reading_groups_path(shelf), params: { reading_group: { name: "Sneaky", age_range: "4_5" } } }, book_gone ],
        [ -> { get reading_group_path(group) }, group_gone ],
        [ -> { get edit_reading_group_path(group) }, group_gone ],
        [ -> { get reading_group_chapter_list_path(group) }, group_gone ],
        [ -> { patch reading_group_path(group), params: { reading_group: { name: "Mine now" } } }, group_gone ],
        [ -> { delete reading_group_path(group) }, group_gone ],
        [ -> { delete grown_up_book_path(shelf) }, book_gone ]
      ].each do |request, notice|
        request.call
        expect(response).to redirect_to(root_path)
        expect(flash[:notice]).to eq(notice)
      end

      expect(group.reload.name).to eq("Bedtime with Mia")
      expect(GrownUpBook.exists?(shelf.id)).to be(true)
      expect(ReadingGroup.count).to eq(1)
    end
  end

  describe "removing a book from the library" do
    include ActiveJob::TestHelper

    before { sign_in_as(alex) }

    it "offers a short remove button and names the book in its confirmation" do
      shelf = alex.shelve!(book)

      get grown_up_book_path(shelf)

      form = page.at_css("form[action='#{grown_up_book_path(shelf)}']")
      expect(form.at_css("button").text).to eq("Remove book")
      expect(form["data-turbo-confirm"]).to eq("Remove Peter Pan and its reading groups?")
    end

    it "removes a catalog book and its groups from the library but keeps the book" do
      shelf = alex.shelve!(book)
      create_group(shelf)

      delete grown_up_book_path(shelf)

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Peter Pan is out of your library.", "Your library is empty")
      expect(ReadingGroup.count).to eq(0)
      expect(Book.exists?(book.id)).to be(true)
    end

    it "deletes an uploaded book, its groups and its files" do
      private_book = create_book(uploader: alex, title: "Private tale")
      private_book.source_file.attach(io: StringIO.new("epub bytes"), filename: "book.epub", content_type: "application/epub+zip")
      shelf = alex.shelve!(private_book)
      create_group(shelf)

      perform_enqueued_jobs { delete grown_up_book_path(shelf) }

      expect(Book.exists?(private_book.id)).to be(false)
      expect(ReadingGroup.count).to eq(0)
      expect(ActiveStorage::Blob.count).to eq(0)
    end

    it "removes an uploaded book and says so even when storage fails to delete its files" do
      private_book = create_book(uploader: alex, title: "Private tale")
      private_book.source_file.attach(io: StringIO.new("epub bytes"), filename: "book.epub", content_type: "application/epub+zip")
      shelf = alex.shelve!(private_book)
      allow(ActiveStorage::Blob.service).to receive(:delete).and_raise(Errno::EACCES)

      delete grown_up_book_path(shelf)

      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("Private tale is out of your library.")
      expect(Book.exists?(private_book.id)).to be(false)
    end
  end
end
