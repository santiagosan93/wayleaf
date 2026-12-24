module QueryCounts
  def query_count(path)
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get path }
    expect(response).to have_http_status(:ok)
    queries.size
  end

  def expect_no_extra_queries(path)
    get path
    before = query_count(path)
    shown = response.body

    yield

    after = query_count(path)
    expect(response.body).not_to eq(shown), "the added records don't show on #{path}, so this proves nothing"
    expect(after).to eq(before), "#{path} ran #{before} queries, and #{after} once more records were added"
  end
end

RSpec.configure do |config|
  config.include QueryCounts, type: :request
end
