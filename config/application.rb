require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module Wayleaf
  class Application < Rails::Application
    config.load_defaults 8.1

    config.autoload_lib(ignore: %w[assets rubocop tasks])

    config.x.allowed_emails = :everyone
  end
end
