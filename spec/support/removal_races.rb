module RemovalRaces
  ROUNDS = 20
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
    it "answers no 404 and no server error, on either side, when the removal of #{removed} lands just after the request read #{reads}" do
      requester, remover = Array.new(2) { signed_in_session }

      statuses = Array.new(3) do
        record = fresh_record

        statuses_of(requester, remover, record, removal_paths(record).fetch(removed)) do |request, removal|
          pausing_after_first_read(reads, request: request, meanwhile: removal)
        end
      end

      expect(statuses.flatten).to all(satisfy("be neither 404 nor 5xx") { |status| status != 404 && status < 500 })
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
