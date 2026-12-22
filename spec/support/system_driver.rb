module ClearBrowserCookiesOnReset
  def execute_cdp(command, **params)
    return super("Network.clearBrowserCookies") if command == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ClearBrowserCookiesOnReset)

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :rack_test
  end

  config.before(:each, type: :system, js: true) do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 900 ]
  end
end
