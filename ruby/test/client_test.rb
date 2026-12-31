# frozen_string_literal: true

# Tests against a local HTTP server that mimics the public API.
$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
require 'minitest/autorun'
require 'socket'
require 'stringio'
require 'answeringservicecare/cli'

PRICING = {
  'heading' => 'Plans & Pricing', 'currency' => 'USD',
  'services' => [
    { 'service' => 'Answering Service', 'plans' => [
      { 'name' => 'Starter', 'billingCycle' => 'monthly', 'price' => '$40', 'priceValue' => 40 },
      { 'name' => 'Starter', 'billingCycle' => 'annual', 'price' => '$36', 'priceValue' => 36 }
    ] },
    { 'service' => 'Live Chat', 'plans' => [{ 'name' => 'Chat', 'billingCycle' => 'monthly', 'price' => '$99' }] }
  ]
}.freeze

class FakeApi
  attr_reader :requests, :url

  def initialize
    @requests = []
    @server = TCPServer.new('127.0.0.1', 0)
    @url = "http://127.0.0.1:#{@server.addr[1]}"
    @thread = Thread.new { loop { serve(@server.accept) } }
  end

  def stop
    @thread.kill
    @server.close
  end

  private

  def serve(socket)
    target = socket.gets.split[1]
    headers = {}
    while (line = socket.gets.chomp) != ''
      name, value = line.split(': ', 2)
      headers[name.downcase] = value
    end
    uri = URI.parse(target)
    query = URI.decode_www_form(uri.query.to_s).to_h
    @requests << { path: uri.path, query: query, headers: headers }
    status, body, type = answer(uri.path, query)
    body = JSON.generate(body) unless body.is_a?(String)
    socket.write "HTTP/1.1 #{status} X\r\nContent-Type: #{type || 'application/json; charset=UTF-8'}\r\n" \
                 "Content-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}"
  ensure
    socket.close
  end

  def answer(path, query)
    case path
    when '/api/v1/company' then [200, { 'name' => 'Answering Service Care', 'description' => 'Café, 24/7' }]
    when '/api/v1/services' then [200, { 'services' => [{ 'name' => 'Answering Service' }] }]
    when '/api/v1/pricing' then [200, PRICING]
    when '/api/v1/search'
      return [200, { 'results' => [{ 'title' => "Result for #{query['q']}" }] }] if query['q'].to_s.length >= 2

      [400, { 'code' => 'rest_invalid_param', 'message' => 'Invalid parameter(s): q',
              'data' => { 'status' => 400, 'params' => { 'q' => 'q must be at least 2 characters long.' } },
              'hint' => 'Check the parameter constraints in the OpenAPI document.',
              'documentation_url' => 'https://answeringservicecare.com/openapi.json' }]
    when '/blocked/company' then [403, '<!DOCTYPE html><title>Just a moment...</title>', 'text/html']
    else [404, { 'code' => 'rest_no_route', 'message' => 'No route was found.', 'hint' => 'No such endpoint.' }]
    end
  end
end

class ClientTest < Minitest::Test
  def setup
    @api = FakeApi.new
    @client = AnsweringServiceCare::Client.new(base_url: "#{@api.url}/api/v1/")
  end

  def teardown
    @api.stop
  end

  def cli(*argv)
    out = StringIO.new
    err = StringIO.new
    [AnsweringServiceCare::CLI.run(argv, out: out, err: err), out.string, err.string]
  end

  def test_defaults_to_production
    assert_equal 'https://answeringservicecare.com/api/v1', AnsweringServiceCare::Client.new.base_url
  end

  def test_company_and_user_agent
    company = @client.get_company
    assert_equal ['Answering Service Care', 'Café, 24/7'], company.values_at('name', 'description')
    request = @api.requests.first
    assert_equal '/api/v1/company', request[:path]
    assert_equal 'application/json', request[:headers]['accept']
    assert_equal "answeringservicecare-ruby/#{AnsweringServiceCare::VERSION}", request[:headers]['user-agent']
  end

  def test_services_returns_the_list
    assert_equal(['Answering Service'], @client.list_services.map { |s| s['name'] })
  end

  def test_pricing_filters
    assert_equal PRICING, @client.get_pricing
    assert_equal(['Live Chat'], @client.get_pricing(service: 'live CHAT')['services'].map { |s| s['service'] })
    annual = @client.get_pricing(billing_cycle: :annual)
    assert_equal [{ 'service' => 'Answering Service', 'plans' => [PRICING['services'][0]['plans'][1]] }], annual['services']
    assert_equal 'Plans & Pricing', annual['heading']
  end

  def test_search_encodes_query_and_limit
    assert_equal [{ 'title' => 'Result for legal & law' }], @client.search('  legal & law ', limit: 5)
    assert_equal({ 'q' => 'legal & law', 'limit' => '5' }, @api.requests.first[:query])
  end

  def test_api_errors_carry_code_hint_and_details
    error = assert_raises(AnsweringServiceCare::ApiError) { @client.search('a') }
    assert_equal [400, 'rest_invalid_param'], [error.status, error.code]
    assert_equal 'Check the parameter constraints in the OpenAPI document.', error.hint
    assert_equal 'https://answeringservicecare.com/openapi.json', error.documentation_url
    assert_includes error.message, 'q must be at least 2 characters long.'
  end

  def test_non_json_response_is_reported
    error = assert_raises(AnsweringServiceCare::ApiError) { AnsweringServiceCare::Client.new(base_url: "#{@api.url}/blocked").get_company }
    assert_equal [403, 'unexpected_response'], [error.status, error.code]
    assert_includes error.message, "wasn't JSON"
  end

  def test_network_error_has_status_zero
    error = assert_raises(AnsweringServiceCare::ApiError) { AnsweringServiceCare::Client.new(base_url: 'http://127.0.0.1:9/api/v1', timeout: 2).get_company }
    assert_equal [0, 'network_error'], [error.status, error.code]
  end

  def test_cli_pricing_with_filters
    status, out, = cli('--base-url', "#{@api.url}/api/v1", 'pricing', '--service', 'answering', '--billing', 'monthly')
    assert_equal 0, status
    assert_equal [{ 'service' => 'Answering Service', 'plans' => [PRICING['services'][0]['plans'][0]] }], JSON.parse(out)['services']
  end

  def test_cli_search_joins_words
    status, out, = cli('--base-url', "#{@api.url}/api/v1", 'search', 'medical', 'answering', '--limit', '3')
    assert_equal 0, status
    assert_equal [{ 'title' => 'Result for medical answering' }], JSON.parse(out)
    assert_equal({ 'q' => 'medical answering', 'limit' => '3' }, @api.requests.first[:query])
  end

  def test_cli_reports_api_errors
    status, _, err = cli('--base-url', "#{@api.url}/api/v2", 'company')
    assert_equal 1, status
    assert_includes err, 'rest_no_route'
    assert_includes err, 'HTTP 404'
  end

  def test_cli_rejects_bad_usage
    assert_equal 2, cli('pricing', '--billing', 'weekly').first
    assert_equal 2, cli('search').first
    assert_equal 2, cli('nonsense').first
  end

  def test_cli_help_and_version
    status, out, = cli
    assert_equal 1, status
    assert_includes out, 'usage: answeringservicecare'
    assert_equal [0, "#{AnsweringServiceCare::VERSION}\n"], cli('--version').first(2)
    assert_equal 0, cli('pricing', '--help').first
  end

  def test_the_gem_points_to_the_official_site
    spec = Gem::Specification.load(File.expand_path('../answeringservicecare.gemspec', __dir__))
    assert_equal 'https://answeringservicecare.com', spec.homepage
    assert_equal spec.homepage, spec.metadata['homepage_uri']
    assert_equal AnsweringServiceCare::VERSION, spec.version.to_s
    assert_empty spec.runtime_dependencies
  end
end
