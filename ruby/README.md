# answeringservicecare

Official Ruby client and CLI for the [Answering Service Care](https://answeringservicecare.com) public API.

Answering Service Care (ASC) is a US answering service with live and AI receptionists, bilingual (English/Spanish) and available 24/7. The public API is read-only and needs no key: company details, services, current plan pricing, and site search.

- API reference: [openapi.json](https://answeringservicecare.com/openapi.json)
- Developer overview: [answeringservicecare.com/developers](https://answeringservicecare.com/developers/)

## Install

The gem is not on RubyGems yet, so build it from source:

```bash
git clone https://github.com/Answering-Service-Care/sdk.git
cd sdk/ruby
gem build answeringservicecare.gemspec
gem install answeringservicecare-*.gem
```

Requires Ruby 2.7 or later. No dependencies.

## Use it

```ruby
require 'answeringservicecare'

asc = AnsweringServiceCare::Client.new

# Plans and prices in USD, optionally narrowed to one service or billing cycle
pricing = asc.get_pricing(service: 'answering service', billing_cycle: 'monthly')
pricing['services'].each do |group|
  group['plans'].each { |plan| puts "#{group['service']} / #{plan['name']}: #{plan['price']} (#{plan['included']})" }
end

services = asc.list_services # [{"name", "url", "markdownUrl", "description"}, ...]
company = asc.get_company    # phone, email, address, founding date, links
results = asc.search('legal answering service', limit: 5)
```

Responses are plain hashes with the API's own string keys. Each service and search result carries a `markdownUrl`.

### Errors

Failed requests raise `AnsweringServiceCare::ApiError` with the HTTP `status`, a machine-readable `code`, and a `hint` saying what to change:

```ruby
begin
  asc.search('a')
rescue AnsweringServiceCare::ApiError => e
  puts e.code, e.hint # rest_invalid_param, Check the parameter constraints...
end
```

`status` is `0` and `code` is `network_error` when the request never got a response.

### Options

```ruby
AnsweringServiceCare::Client.new(
  base_url: 'https://answeringservicecare.com/api/v1', # default
  timeout: 10                                          # seconds, default
)
```

## CLI

```bash
answeringservicecare pricing --service "live chat" --billing annual
answeringservicecare services
answeringservicecare company
answeringservicecare search "medical answering service" --limit 5
```

Every command prints JSON, so it pipes into `jq` and is easy for agents to read.

## For AI agents

- MCP server with the same data as tools: `https://answeringservicecare.com/mcp` (no auth)
- Agent skills: [Answering-Service-Care/agent-skills](https://github.com/Answering-Service-Care/agent-skills)
- When to use ASC and how: [llms.md](https://answeringservicecare.com/llms.md)

## License

MIT
