# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

module GoDaddy
  module Orders
    class Client
      BASE_URL = "https://api.godaddy.com/v1/orders"

      def initialize(api_key:, api_secret:, environment: :production)
        @api_key = api_key
        @api_secret = api_secret
        @base_url = environment == :ote ? "https://api.ote-godaddy.com/v1/orders" : BASE_URL
      end

      def list_orders(params = {})
        get("", params)
      end

      def get_order(order_id)
        get("/#{order_id}")
      end

      private

      def get(path, params = {})
        uri = URI("#{@base_url}#{path}")
        uri.query = URI.encode_www_form(params) unless params.empty?

        request = Net::HTTP::Get.new(uri)
        headers(request)

        execute_request(uri, request)
      end

      def headers(request)
        request["Authorization"] = "sso-key #{@api_key}:#{@api_secret}"
        request["Content-Type"] = "application/json"
        request["Accept"] = "application/json"
      end

      def execute_request(uri, request)
        response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
          http.request(request)
        end

        handle_response(response)
      end

      def handle_response(response)
        case response.code.to_i
        when 200..299
          JSON.parse(response.body)
        when 400
          raise BadRequestError, parse_error_message(response)
        when 401
          raise UnauthorizedError, parse_error_message(response)
        when 403
          raise ForbiddenError, parse_error_message(response)
        when 404
          raise NotFoundError, parse_error_message(response)
        when 422
          raise UnprocessableEntityError, parse_error_message(response)
        when 429
          raise RateLimitError, parse_error_message(response)
        when 500..599
          raise ServerError, parse_error_message(response)
        else
          raise APIError, "Unexpected response code: #{response.code}"
        end
      end

      def parse_error_message(response)
        body = JSON.parse(response.body)
        body["message"] || body["error"] || response.body
      rescue JSON::ParserError
        response.body
      end
    end

    class APIError < StandardError; end
    class BadRequestError < APIError; end
    class UnauthorizedError < APIError; end
    class ForbiddenError < APIError; end
    class NotFoundError < APIError; end
    class UnprocessableEntityError < APIError; end
    class RateLimitError < APIError; end
    class ServerError < APIError; end
  end
end
