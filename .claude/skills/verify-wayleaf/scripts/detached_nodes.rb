require "capybara"
require "capybara/selenium/node"

module DetachedNodes
  DETACHED = "does not belong to the document"

  def visible?
    super
  rescue Selenium::WebDriver::Error::UnknownError => error
    raise unless error.message.include?(DETACHED)

    raise Selenium::WebDriver::Error::StaleElementReferenceError, error.message
  end
end

Capybara::Selenium::Node.prepend(DetachedNodes)
