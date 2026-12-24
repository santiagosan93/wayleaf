module QueryCounts
  def queries_in
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] unless %w[ SCHEMA TRANSACTION ].include?(payload[:name]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    queries
  end

  def expect_no_extra_queries(path, &add_records)
    get path
    shown = nil

    load_page = lambda do
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to eq(shown), "the added records don't show on #{path}, so this proves nothing"
      shown = response.body
    end

    expect_same_queries(path, load_page, &add_records)
  end

  def expect_same_queries(name, work)
    before = queries_in { work.call }
    yield
    after = queries_in { work.call }

    expect(after.size).to eq(before.size), "#{name} ran #{before.size} queries, and #{after.size} once more records were added. #{repeated(after)}"
  end

  private

    def repeated(queries)
      shapes = queries.map { |sql| sql.gsub(/\$\d+/, "?").truncate(160) }.tally
      "Most repeated: #{shapes.max_by(3) { |_, times| times }.map { |shape, times| "#{times}x #{shape}" }.join("; ")}"
    end
end

RSpec.configure do |config|
  config.include QueryCounts
end
