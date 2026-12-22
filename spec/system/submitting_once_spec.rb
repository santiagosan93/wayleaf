require "rails_helper"

RSpec.describe "Submitting a form only once", js: true do
  def sign_in_as(name:, email:)
    mock_google_sign_in(name: name, email: email)
    visit root_path
    click_button "Sign in with Google"
    expect(page).to have_text("Your library")
  end

  def hold_submissions
    page.execute_script(<<~JS)
      window.submissions = 0
      document.addEventListener("submit", (event) => {
        window.submissions += 1
        event.preventDefault()
      })
    JS
  end

  before { sign_in_as(name: "Alex Rivera", email: "alex@example.com") }

  it "disables the upload button once the form is submitted" do
    visit new_book_path
    attach_file "EPUB file", build_epub(title: "Tiny Tale")
    hold_submissions

    click_button "Upload book"

    expect(page).to have_button("Uploading…", disabled: true)
    expect(page.evaluate_script("window.submissions")).to eq(1)
    page.execute_script("document.querySelector('input[type=submit][disabled]').click()")
    expect(page.evaluate_script("window.submissions")).to eq(1)
  end

  it "disables the approve button once the chapter list is submitted" do
    visit new_book_path
    attach_file "EPUB file", build_epub(title: "Tiny Tale")
    click_button "Upload book"
    expect(page).to have_text("Check the chapters of Tiny Tale")
    hold_submissions

    click_button "Approve chapter list"

    expect(page).to have_button("Approving…", disabled: true)
  end
end
