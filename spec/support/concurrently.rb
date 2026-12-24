module Concurrently
  TABLES_TO_KEEP = %w[ schema_migrations ar_internal_metadata ].freeze

  def signed_in_session
    session = open_session
    session.get "/auth/google_oauth2/callback"
    session
  end

  def concurrently(*blocks)
    ready = Queue.new
    start = Queue.new

    threads = blocks.map do |block|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          connection.verify!
          ready << true
          start.pop
          block.call
        end
      end
    end

    blocks.size.times { ready.pop(timeout: 10) }
    blocks.size.times { start << :go }
    threads.map(&:value)
  end

  def pausing_after_read(table, number, request:, meanwhile:)
    requester = Thread.current
    reads = 0
    meanwhile_result = nil

    pause = lambda do |*, payload|
      next unless Thread.current == requester && meanwhile_result.nil? && payload[:sql].match?(/\ASELECT\b.*\bFROM "#{table}"/m)
      next if payload[:connection].transaction_open?

      reads += 1
      next unless reads == number

      meanwhile_result = :running

      other = Thread.new do
        ActiveRecord::Base.connection_pool.with_connection { meanwhile.call }
      end

      raise "the request held a lock the other block needed" unless other.join(10)

      meanwhile_result = other.value
    end

    request_result = ActiveSupport::Notifications.subscribed(pause, "sql.active_record") { request.call }
    [ request_result, meanwhile_result ]
  end

  def self.truncate_all
    tables = ActiveRecord::Base.connection.tables - TABLES_TO_KEEP
    ActiveRecord::Base.connection.execute("TRUNCATE #{tables.map { |table| ActiveRecord::Base.connection.quote_table_name(table) }.join(", ")} RESTART IDENTITY CASCADE")
  end
end

RSpec.shared_context "with concurrent requests" do
  include Concurrently

  self.use_transactional_tests = false

  after { Concurrently.truncate_all }
end

RSpec.configure do |config|
  config.include_context "with concurrent requests", :concurrent
end
