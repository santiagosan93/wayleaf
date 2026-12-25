class ApplicationJob < ActiveJob::Base
  def self.drop_once_removed(model)
    around_perform do |job, work|
      work.call
    rescue StandardError => error
      raise if model.exists?(job.arguments.first)

      Rails.logger.info("[#{job.class.name}] Dropped, #{model.name} #{job.arguments.first} was removed: #{error.class}")
    end
  end
end
