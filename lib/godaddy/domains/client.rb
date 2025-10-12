# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

module GoDaddy
  module Domains
    class APIError < StandardError
      attr_reader :code, :response

      def initialize(message, code: nil, response: nil)
        super(message)
        @code = code
        @response = response
      end
    end

    class DomainsClient
      BASE_URL = "https://api.godaddy.com/v1"

      attr_reader :api_key, :api_secret

      def initialize(api_key:, api_secret:, environment: :production)
        @api_key = api_key
        @api_secret = api_secret
        @base_url = environment == :production ? BASE_URL : "https://api.ote-godaddy.com/v1"
      end

      # Domain operations

      def list_domains(statuses: nil, status_groups: nil, limit: 1000, marker: nil, includes: nil, modified_date: nil)
        params = build_params(
          statuses: statuses,
          statusGroups: status_groups,
          limit: limit,
          marker: marker,
          includes: includes,
          modifiedDate: modified_date,
        )
        get("/domains", params)
      end

      def get_domain(domain)
        get("/domains/#{domain}")
      end

      def check_availability(domain, check_type: "FULL", for_transfer: false)
        get("/domains/available", domain: domain, checkType: check_type, forTransfer: for_transfer)
      end

      def purchase_domain(domain, consent:, contact_admin:, contact_billing:, contact_registrant:, contact_tech:, **options)
        body = {
          domain: domain,
          consent: consent,
          contactAdmin: contact_admin,
          contactBilling: contact_billing,
          contactRegistrant: contact_registrant,
          contactTech: contact_tech,
        }.merge(options)
        post("/domains/purchase", body)
      end

      def suggest_domains(query, country: nil, city: nil, sources: nil, tlds: nil, length_max: nil, length_min: nil, limit: nil, wait_ms: nil)
        params = build_params(
          query: query,
          country: country,
          city: city,
          sources: sources,
          tlds: tlds,
          lengthMax: length_max,
          lengthMin: length_min,
          limit: limit,
          waitMs: wait_ms,
        )
        get("/domains/suggest", params)
      end

      def update_domain(domain, **updates)
        patch("/domains/#{domain}", updates)
      end

      def cancel_domain(domain)
        delete("/domains/#{domain}")
      end

      def renew_domain(domain)
        post("/domains/#{domain}/renew")
      end

      def transfer_domain(domain, auth_code:, consent:, **options)
        body = { authCode: auth_code, consent: consent }.merge(options)
        post("/domains/#{domain}/transfer", body)
      end

      # DNS Records operations

      def get_dns_records(domain, type: nil, name: nil)
        path = "/domains/#{domain}/records"
        path += "/#{type}" if type
        path += "/#{name}" if name
        get(path)
      end

      def replace_dns_records(domain, records)
        put("/domains/#{domain}/records", records)
      end

      def replace_dns_records_by_type(domain, type, records)
        put("/domains/#{domain}/records/#{type}", records)
      end

      def replace_dns_records_by_type_and_name(domain, type, name, records)
        put("/domains/#{domain}/records/#{type}/#{name}", records)
      end

      def add_dns_records(domain, records)
        patch("/domains/#{domain}/records", records)
      end

      def delete_dns_records_by_type(domain, type)
        delete("/domains/#{domain}/records/#{type}")
      end

      def delete_dns_records_by_type_and_name(domain, type, name)
        delete("/domains/#{domain}/records/#{type}/#{name}")
      end

      # Contacts operations

      def get_domain_contacts(domain)
        get("/domains/#{domain}/contacts")
      end

      def update_domain_contacts(domain, contacts)
        patch("/domains/#{domain}/contacts", contacts)
      end

      # Privacy operations

      def get_privacy(domain)
        get("/domains/#{domain}/privacy")
      end

      def purchase_privacy(domain, consent)
        post("/domains/#{domain}/privacy/purchase", { consent: consent })
      end

      def delete_privacy(domain)
        delete("/domains/#{domain}/privacy")
      end

      # Forwarding operations

      def get_forwarding(domain)
        get("/domains/#{domain}/forwarding")
      end

      def update_forwarding(domain, fqdn:, **options)
        body = { fqdn: fqdn }.merge(options)
        put("/domains/#{domain}/forwarding", body)
      end

      # Nameservers operations

      def get_nameservers(domain)
        get("/domains/#{domain}/nameServers")
      end

      def update_nameservers(domain, nameservers)
        put("/domains/#{domain}/nameServers", { nameServers: nameservers })
      end

      # Verification operations

      def verify_email(domain)
        post("/domains/#{domain}/verifyRegistrantEmail")
      end

      private

      def get(path, params = {})
        request(:get, path, params: params)
      end

      def post(path, body = nil)
        request(:post, path, body: body)
      end

      def put(path, body = nil)
        request(:put, path, body: body)
      end

      def patch(path, body = nil)
        request(:patch, path, body: body)
      end

      def delete(path)
        request(:delete, path)
      end

      def request(method, path, params: {}, body: nil)
        uri = URI("#{@base_url}#{path}")
        uri.query = URI.encode_www_form(params) unless params.empty?

        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true

        request = case method
        when :get then Net::HTTP::Get.new(uri)
        when :post then Net::HTTP::Post.new(uri)
        when :put then Net::HTTP::Put.new(uri)
        when :patch then Net::HTTP::Patch.new(uri)
        when :delete then Net::HTTP::Delete.new(uri)
        end

        request["Authorization"] = "sso-key #{@api_key}:#{@api_secret}"
        request["Content-Type"] = "application/json"
        request["Accept"] = "application/json"

        if body
          request.body = body.is_a?(String) ? body : body.to_json
        end

        response = http.request(request)

        handle_response(response)
      end

      def handle_response(response)
        case response.code.to_i
        when 200..299
          return if response.body.nil? || response.body.empty?

          JSON.parse(response.body)
        when 400
          raise APIError.new("Bad Request: #{response.body}", code: response.code, response: response)
        when 401
          raise APIError.new("Unauthorized: Invalid API credentials", code: response.code, response: response)
        when 403
          raise APIError.new("Forbidden: Access denied", code: response.code, response: response)
        when 404
          raise APIError.new("Not Found: #{response.body}", code: response.code, response: response)
        when 422
          raise APIError.new("Unprocessable Entity: #{response.body}", code: response.code, response: response)
        when 429
          raise APIError.new("Rate Limit Exceeded", code: response.code, response: response)
        when 500..599
          raise APIError.new("Server Error: #{response.body}", code: response.code, response: response)
        else
          raise APIError.new("Unexpected response: #{response.code} - #{response.body}", code: response.code, response: response)
        end
      end

      def build_params(params)
        params.reject { |_, v| v.nil? }
      end
    end
  end
end
