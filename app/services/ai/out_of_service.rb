module Ai
  class OutOfService < Unavailable
    def reason
      "out_of_service"
    end
  end
end
