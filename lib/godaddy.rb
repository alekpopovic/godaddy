# frozen_string_literal: true

require_relative "godaddy/version"
require_relative "godaddy/domains/client"
require_relative "godaddy/orders/client"

module Godaddy
  class APIError < StandardError
    attr_reader :code, :response

    def initialize(message, code: nil, response: nil)
      super(message)
      @code = code
      @response = response
    end
  end
end
