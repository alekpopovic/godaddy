# frozen_string_literal: true

require "spec_helper"
require_relative "../lib/godaddy/orders/client"

RSpec.describe(GoDaddy::Orders::Client) do
  let(:api_key) { "test_api_key" }
  let(:api_secret) { "test_api_secret" }
  let(:client) { described_class.new(api_key: api_key, api_secret: api_secret) }
  let(:ote_client) { described_class.new(api_key: api_key, api_secret: api_secret, environment: :ote) }

  describe "#initialize" do
    it "sets the api_key and api_secret" do
      expect(client.instance_variable_get(:@api_key)).to(eq(api_key))
      expect(client.instance_variable_get(:@api_secret)).to(eq(api_secret))
    end

    context "when environment is production" do
      it "uses the production base URL" do
        expect(client.instance_variable_get(:@base_url)).to(eq("https://api.godaddy.com/v1/orders"))
      end
    end

    context "when environment is ote" do
      it "uses the OTE base URL" do
        expect(ote_client.instance_variable_get(:@base_url)).to(eq("https://api.ote-godaddy.com/v1/orders"))
      end
    end
  end

  describe "#list_orders" do
    let(:mock_response) { instance_double(Net::HTTPOK, code: "200", body: '[{"orderId": "123"}]') }
    let(:uri) { URI("https://api.godaddy.com/v1/orders") }

    before do
      allow(Net::HTTP).to(receive(:start).and_return(mock_response))
    end

    it "makes a GET request to the orders endpoint" do
      expect(Net::HTTP).to(receive(:start).with("api.godaddy.com", 443, use_ssl: true))
      client.list_orders
    end

    it "returns parsed JSON response" do
      result = client.list_orders
      expect(result).to(eq([{ "orderId" => "123" }]))
    end

    context "with query parameters" do
      let(:params) { { status: "COMPLETE", limit: 10 } }
      let(:uri_with_params) { URI("https://api.godaddy.com/v1/orders?status=COMPLETE&limit=10") }

      it "includes parameters in the query string" do
        request = nil
        allow(Net::HTTP).to(receive(:start)) do |hostname, port, _options, &block|
          http = Net::HTTP.new(hostname, port)
          request = block.call(http)
          mock_response
        end

        client.list_orders(params)
        expect(request.uri.query).to(include("status=COMPLETE"))
        expect(request.uri.query).to(include("limit=10"))
      end
    end

    it "sets the correct headers" do
      request = nil
      allow(Net::HTTP).to(receive(:start)) do |hostname, port, _options, &block|
        http = Net::HTTP.new(hostname, port)
        request = block.call(http)
        mock_response
      end

      client.list_orders

      expect(request["Authorization"]).to(eq("sso-key #{api_key}:#{api_secret}"))
      expect(request["Content-Type"]).to(eq("application/json"))
      expect(request["Accept"]).to(eq("application/json"))
    end
  end

  describe "#get_order" do
    let(:order_id) { "ORDER123" }
    let(:mock_response) { instance_double(Net::HTTPOK, code: "200", body: '{"orderId": "ORDER123"}') }

    before do
      allow(Net::HTTP).to(receive(:start).and_return(mock_response))
    end

    it "makes a GET request to the specific order endpoint" do
      request = nil
      allow(Net::HTTP).to(receive(:start)) do |hostname, port, _options, &block|
        http = Net::HTTP.new(hostname, port)
        request = block.call(http)
        mock_response
      end

      client.get_order(order_id)
      expect(request.uri.path).to(end_with("/ORDER123"))
    end

    it "returns parsed JSON response" do
      result = client.get_order(order_id)
      expect(result).to(eq({ "orderId" => "ORDER123" }))
    end
  end

  describe "error handling" do
    context "when response is 400 Bad Request" do
      let(:error_body) { '{"message": "Invalid request"}' }
      let(:mock_response) { instance_double(Net::HTTPBadRequest, code: "400", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises BadRequestError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::BadRequestError, "Invalid request"))
      end
    end

    context "when response is 401 Unauthorized" do
      let(:error_body) { '{"message": "Unauthorized access"}' }
      let(:mock_response) { instance_double(Net::HTTPUnauthorized, code: "401", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises UnauthorizedError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::UnauthorizedError, "Unauthorized access"))
      end
    end

    context "when response is 403 Forbidden" do
      let(:error_body) { '{"message": "Access forbidden"}' }
      let(:mock_response) { instance_double(Net::HTTPForbidden, code: "403", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises ForbiddenError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::ForbiddenError, "Access forbidden"))
      end
    end

    context "when response is 404 Not Found" do
      let(:error_body) { '{"message": "Order not found"}' }
      let(:mock_response) { instance_double(Net::HTTPNotFound, code: "404", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises NotFoundError" do
        expect { client.get_order("INVALID") }.to(raise_error(GoDaddy::Orders::NotFoundError, "Order not found"))
      end
    end

    context "when response is 422 Unprocessable Entity" do
      let(:error_body) { '{"message": "Validation failed"}' }
      let(:mock_response) { instance_double(Net::HTTPUnprocessableEntity, code: "422", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises UnprocessableEntityError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::UnprocessableEntityError, "Validation failed"))
      end
    end

    context "when response is 429 Rate Limit" do
      let(:error_body) { '{"message": "Rate limit exceeded"}' }
      let(:mock_response) { instance_double(Net::HTTPTooManyRequests, code: "429", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises RateLimitError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::RateLimitError, "Rate limit exceeded"))
      end
    end

    context "when response is 500 Server Error" do
      let(:error_body) { '{"message": "Internal server error"}' }
      let(:mock_response) { instance_double(Net::HTTPInternalServerError, code: "500", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises ServerError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::ServerError, "Internal server error"))
      end
    end

    context "when response has error field instead of message" do
      let(:error_body) { '{"error": "Something went wrong"}' }
      let(:mock_response) { instance_double(Net::HTTPBadRequest, code: "400", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "parses the error field" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::BadRequestError, "Something went wrong"))
      end
    end

    context "when response body is not valid JSON" do
      let(:error_body) { "Plain text error message" }
      let(:mock_response) { instance_double(Net::HTTPBadRequest, code: "400", body: error_body) }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "returns the raw body" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::BadRequestError, "Plain text error message"))
      end
    end

    context "when response code is unexpected" do
      let(:mock_response) { instance_double(Net::HTTPResponse, code: "418", body: "I'm a teapot") }

      before do
        allow(Net::HTTP).to(receive(:start).and_return(mock_response))
      end

      it "raises generic APIError" do
        expect { client.list_orders }.to(raise_error(GoDaddy::Orders::APIError, "Unexpected response code: 418"))
      end
    end
  end

  describe "successful responses" do
    context "when response code is in 200-299 range" do
      let(:response_body) { '{"success": true}' }

      [200, 201, 204, 299].each do |code|
        context "with code #{code}" do
          let(:mock_response) { instance_double(Net::HTTPSuccess, code: code.to_s, body: response_body) }

          before do
            allow(Net::HTTP).to(receive(:start).and_return(mock_response))
          end

          it "returns parsed JSON" do
            result = client.list_orders
            expect(result).to(eq({ "success" => true }))
          end
        end
      end
    end
  end

  describe "error class hierarchy" do
    it "all custom errors inherit from APIError" do
      expect(GoDaddy::Orders::BadRequestError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::UnauthorizedError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::ForbiddenError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::NotFoundError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::UnprocessableEntityError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::RateLimitError).to(be < GoDaddy::Orders::APIError)
      expect(GoDaddy::Orders::ServerError).to(be < GoDaddy::Orders::APIError)
    end

    it "APIError inherits from StandardError" do
      expect(GoDaddy::Orders::APIError).to(be < StandardError)
    end
  end
end
