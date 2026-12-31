# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

module AnsweringServiceCare
  DEFAULT_BASE_URL = 'https://answeringservicecare.com/api/v1'
  DOCS_URL = 'https://answeringservicecare.com/developers/'
  private_constant :DOCS_URL

  # An error response from the API, or a response that wasn't the API's JSON.
  class ApiError < StandardError
    # HTTP status, or 0 when the request never got a response.
    attr_reader :status
    # Machine-readable code, e.g. "rest_no_route" or "rest_invalid_param".
    attr_reader :code
    # What to change to make the request succeed.
    attr_reader :hint
    attr_reader :documentation_url

    def initialize(message, status:, code:, hint: nil, documentation_url: nil)
      super(hint ? "#{message} #{hint}" : message)
      @status = status
      @code = code
      @hint = hint
      @documentation_url = documentation_url
    end
  end

  # Read-only access to ASC's company details, services, pricing, and site
  # search. Responses are plain hashes with the API's own string keys.
  class Client
    NETWORK_ERRORS = [SystemCallError, SocketError, Timeout::Error, IOError, OpenSSL::SSL::SSLError, Net::ProtocolError].freeze
    private_constant :NETWORK_ERRORS

    attr_reader :base_url, :timeout

    def initialize(base_url: DEFAULT_BASE_URL, timeout: 10)
      @base_url = base_url.sub(%r{/+\z}, '')
      @timeout = timeout
    end

    # Company profile: description, phone, email, postal address, founding
    # date, social profiles, key links.
    def get_company
      get('/company')
    end

    # Every service ASC offers, with a description, page URL and markdown URL.
    def list_services
      get('/services').fetch('services', [])
    end

    # Current plans and prices in USD, grouped by service.
    #
    # +service+ keeps only services whose name contains it (case-insensitive),
    # e.g. "answering service" or "live chat". +billing_cycle+ keeps only
    # "monthly" or only "annual" plans.
    def get_pricing(service: nil, billing_cycle: nil)
      pricing = get('/pricing')
      services = pricing.fetch('services', [])
      services = services.select { |group| group['service'].downcase.include?(service.downcase) } unless service.to_s.empty?
      unless billing_cycle.to_s.empty?
        services = services.map { |group| group.merge('plans' => group['plans'].select { |plan| plan['billingCycle'] == billing_cycle.to_s }) }
        services = services.reject { |group| group['plans'].empty? }
      end
      pricing.merge('services' => services)
    end

    # Full-text search over ASC's service, industry, location and blog pages
    # (2-200 characters, up to 20 results).
    def search(query, limit: nil)
      params = { 'q' => query.strip }
      params['limit'] = limit.to_s if limit
      get("/search?#{URI.encode_www_form(params)}").fetch('results', [])
    end

    private

    def get(path)
      url = "#{base_url}#{path}"
      uri = URI.parse(url)
      request = Net::HTTP::Get.new(uri, 'Accept' => 'application/json', 'User-Agent' => "answeringservicecare-ruby/#{VERSION}")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: timeout, read_timeout: timeout) do |http|
        http.request(request)
      end
      parse(response, url)
    rescue *NETWORK_ERRORS => e
      raise ApiError.new("Could not reach #{url}: #{e.message}.", status: 0, code: 'network_error',
                         hint: 'Check the connection and try again.', documentation_url: DOCS_URL)
    end

    def parse(response, url)
      status = response.code.to_i
      is_json = response['Content-Type'].to_s.include?('json')
      body = parse_json(response.body) if is_json
      return body if status.between?(200, 299) && body

      error = body.is_a?(Hash) ? body : {}
      message = error['message'] || "Unexpected #{status} response from #{url}."
      details = invalid_params(error).join(' ')
      hint = error['hint'] || (is_json ? nil : "The response wasn't JSON; the request may have been blocked. Try again shortly.")
      raise ApiError.new(details.empty? ? message : "#{message} (#{details})", status: status,
                         code: error['code'] || 'unexpected_response', hint: hint,
                         documentation_url: error['documentation_url'] || DOCS_URL)
    end

    def parse_json(text)
      JSON.parse(text.dup.force_encoding(Encoding::UTF_8))
    rescue JSON::ParserError
      nil
    end

    def invalid_params(error)
      params = error['data'].is_a?(Hash) ? error['data']['params'] : nil
      params.is_a?(Hash) ? params.values : []
    end
  end
end
