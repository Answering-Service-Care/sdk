# frozen_string_literal: true

require 'json'
require 'optparse'
require_relative '../answeringservicecare'

module AnsweringServiceCare
  # answeringservicecare: command-line access to the public API. Every command
  # prints JSON, so the output can be piped to jq or read by an agent.
  class CLI
    BILLING = %w[monthly annual].freeze

    def self.run(argv, out: $stdout, err: $stderr)
      new(out, err).run(argv.dup)
    end

    def initialize(out, err)
      @out = out
      @err = err
      @options = { base_url: DEFAULT_BASE_URL }
    end

    # The exit status: 0, 1 for an API error or no command, 2 for bad usage.
    def run(argv)
      parser.order!(argv)
      return 0 if @finished

      command = argv.shift
      if command.nil?
        @out.puts parser.help
        return 1
      end
      words = parser.parse(argv)
      return 0 if @finished

      @out.puts JSON.pretty_generate(call(command, words))
      0
    rescue OptionParser::ParseError => e
      @err.puts "answeringservicecare: #{e.message}", 'Run answeringservicecare --help for the commands.'
      2
    rescue ApiError => e
      @err.puts "#{e.message} (#{e.code}#{", HTTP #{e.status}" unless e.status.zero?})"
      1
    end

    private

    def call(command, words)
      client = Client.new(base_url: @options[:base_url])
      case command
      when 'company' then client.get_company
      when 'services' then client.list_services
      when 'pricing' then client.get_pricing(service: @options[:service], billing_cycle: @options[:billing])
      when 'search'
        raise OptionParser::MissingArgument, 'words to search for' if words.empty?

        client.search(words.join(' '), limit: @options[:limit])
      else raise OptionParser::InvalidArgument, "unknown command #{command}"
      end
    end

    def parser
      @parser ||= OptionParser.new do |o|
        o.banner = <<~TEXT
          usage: answeringservicecare [options] <command>

          Read-only facts about Answering Service Care (ASC), a US answering service with
          live and AI receptionists. No API key needed. Output is JSON.

          commands:
              company                          Company profile and contact details
              services                         Services ASC offers
              pricing                          Current plans and prices
              search WORDS                     Search ASC's pages and articles

          options:
        TEXT
        o.on('--service NAME', 'pricing: only this service, e.g. "live chat"') { |v| @options[:service] = v }
        o.on('--billing CYCLE', BILLING, 'pricing: only monthly or only annual plans') { |v| @options[:billing] = v }
        o.on('--limit N', Integer, 'search: maximum results, 1-20 (default 10)') { |v| @options[:limit] = v }
        o.on('--base-url URL', "API base URL (default #{DEFAULT_BASE_URL})") { |v| @options[:base_url] = v }
        o.on('-v', '--version', 'Show the version') { finish(VERSION) }
        o.on('-h', '--help', 'Show this help') { finish(o.help) }
        o.separator <<~TEXT

          examples:
            answeringservicecare pricing --service "answering service" --billing monthly
            answeringservicecare search "legal answering service" --limit 5

          docs: https://answeringservicecare.com/developers/
        TEXT
      end
    end

    def finish(text)
      @out.puts text unless @finished
      @finished = true
    end
  end
end
