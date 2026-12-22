require "selenium-webdriver"

module DetachedNodes
  DETACHED = "does not belong to the document"

  def error
    found = super
    return found unless found.is_a?(Selenium::WebDriver::Error::UnknownError) && found.message.include?(DETACHED)

    Selenium::WebDriver::Error::StaleElementReferenceError.new(found.message)
  end
end

Selenium::WebDriver::Remote::Response.prepend(DetachedNodes)
