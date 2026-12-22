Rails.application.config.after_initialize do
  Ai::Config.validate!
end
