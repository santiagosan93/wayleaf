module Ai
  class OutOfCredit < OutOfService
    def initialize(message, model:)
      super(message)
      @model = model
    end

    def reason
      "#{@model}_out_of_credit"
    end
  end
end
