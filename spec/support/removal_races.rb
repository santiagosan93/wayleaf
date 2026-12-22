module RemovalRaces
  ROUNDS = 20
  MOST_READS = 10
end

RSpec.shared_examples "a request racing a removal" do |reads:, removing:|
  def statuses_of(requester, remover, record, removal_path)
    request = lambda do
      send_request(requester, record)
      requester.response.status
    end

    removal = lambda do
      remover.delete(removal_path)
      remover.response.status
    end

    yield request, removal
  end

  removing.each do |removed|
    it "answers no 404 and no server error, on either side, when the removal of #{removed} lands just after any read of #{reads} by the request" do
      requester, remover = Array.new(2) { signed_in_session }
      statuses = []

      (1..RemovalRaces::MOST_READS).each do |read|
        record = fresh_record

        request_status, removal_status = statuses_of(requester, remover, record, removal_paths(record).fetch(removed)) do |request, removal|
          pausing_after_read(reads, read, request: request, meanwhile: removal)
        end

        statuses << request_status
        break unless removal_status

        statuses << removal_status
      end

      expect(statuses.size).not_to eq(1), "the request never read #{reads}"
      expect(statuses.size.odd?).to be(true), "the request read #{reads} more than #{RemovalRaces::MOST_READS} times"
      expect(statuses).to all(satisfy("be neither 404 nor 5xx") { |status| status != 404 && status < 500 })
    end

    it "answers no 404 and no server error, on either side, when it races the removal of #{removed}" do
      requester, remover = Array.new(2) { signed_in_session }

      statuses = Array.new(RemovalRaces::ROUNDS) do
        record = fresh_record

        statuses_of(requester, remover, record, removal_paths(record).fetch(removed)) do |request, removal|
          concurrently(request, removal)
        end
      end

      expect(statuses.flatten).to all(satisfy("be neither 404 nor 5xx") { |status| status != 404 && status < 500 })
    end
  end
end
