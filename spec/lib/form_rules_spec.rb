require "rails_helper"

RSpec.describe "Form rules" do
  let(:once) { 'controller: "submit-once", action: "submit->submit-once#disable"' }
  let(:button) { '  = form.submit "Save", data: {submit_once_target: "button"}' }

  def problems(*lines)
    UnguardedForms.new(lines.join("\n")).problems
  end

  it "locks every form and button that writes data on the first click" do
    expect(UnguardedForms.in_views).to be_empty
  end

  it "flags a form that writes with no guard, and one whose guard hears nothing" do
    expect(problems("= form_with url: books_path do |form|", '  = form.submit "Save"')).to contain_exactly(/view:1: form_with writes data but doesn't lock/)
    expect(problems('= form_with url: "/", data: {controller: "submit-once", action: "pageshow@window->submit-once#restore"} do |form|', button)).to contain_exactly(/doesn't lock/)
  end

  it "flags a guarded form whose button is not the target" do
    expect(problems("= form_with url: books_path, data: {#{once}} do |form|", '  = form.submit "Save"')).to contain_exactly(/no submit_once_target/)
  end

  it "flags a button_to with no guard, also inside a tag, and a guard put on the button instead of its form" do
    expect(problems('%p= button_to "Go", books_path')).to contain_exactly(/button_to writes data/)
    expect(problems("= button_to \"Go\", books_path, data: {#{once}, submit_once_target: \"button\"}")).to contain_exactly(/button_to writes data/)
  end

  it "flags a link that writes and a bare form tag" do
    expect(problems('= link_to "Remove", book_path, data: {turbo_method: :delete}')).to contain_exactly(/a link writes data/)
    expect(problems('%form{action: "/books", method: "post"}')).to contain_exactly(/bare %form/)
  end

  it "accepts guarded writes, searches, plain links, autosaves and forms for browsers without JavaScript" do
    expect(problems(
      "= form_with url: books_path, data: {#{once}} do |form|", button,
      "= button_to \"Go\", books_path, data: {submit_once_target: \"button\"}, form: {data: {#{once}}}",
      "= form_with url: books_path, method: :get do |form|", '  = form.submit "Search"',
      '= link_to "Library", root_path, class: "underline"',
      '= form_with model: group, data: {controller: "section-autosave"} do |form|', "  = form.check_box :sections",
      "%noscript", "  = form_with url: books_path do |form|", '    = form.submit "Save"'
    )).to be_empty
  end
end
