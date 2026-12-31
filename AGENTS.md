# AGENTS.md

Official JavaScript, Python, Go, and Ruby clients for the Answering Service Care public API (`https://answeringservicecare.com/api/v1`, described by `/openapi.json`). The JavaScript and Python packages are published as `answeringservicecare` and the Go module as `github.com/Answering-Service-Care/sdk/go`; the Ruby gem, also `answeringservicecare`, is built here and not on RubyGems yet; all have no runtime dependencies and expose the same four calls plus an `answeringservicecare` CLI that prints JSON.

## Layout

- `js/`: TypeScript source in `src/` (`index.ts` client, `cli.ts` commands, `bin.ts` executable), vitest tests in `test/`.
- `python/`: package in `src/answeringservicecare/` (`client.py`, `types.py`, `cli.py`), pytest tests in `tests/` that run against a local HTTP server.
- `go/`: module `github.com/Answering-Service-Care/sdk/go` (`answeringservicecare.go` client and types), CLI in `cmd/answeringservicecare/`, tests against `httptest` servers.
- `ruby/`: gem `answeringservicecare` (`lib/answeringservicecare/client.rb`, `cli.rb`), minitest tests in `test/` that run against a local socket server.

## Commands

```bash
# JavaScript (Node 20+)
cd js && npm ci && npm run typecheck && npm test && npm run build

# Python (3.9+)
cd python && python -m venv .venv && . .venv/bin/activate
pip install -e . pytest mypy && pytest && mypy --strict src

# Go (1.21+)
cd go && go vet ./... && go test ./...

# Ruby (2.7+)
cd ruby && ruby test/client_test.rb && gem build answeringservicecare.gemspec
```

Try either CLI against a local copy of the site with `--base-url http://localhost:8080/api/v1`.

## Releasing the Ruby gem

1. Set the version in `ruby/lib/answeringservicecare/version.rb` and merge to `main`.
2. First release only: switch `README.md`, `ruby/README.md` and the top of this file from installing from source to `gem install answeringservicecare`. The readme ships inside the gem.
3. In GitHub, open Actions, choose "Release Ruby gem", then "Run workflow" on `main`. Leave the version blank to test and build only, or type the version to publish it. The first release also needs the RubyGems account ID.

A published version can't be replaced, only withdrawn, so do the blank run first.

## Rules

- Keep the four packages in step: same methods, same filter behavior, same error fields (`status`, `code`, `hint`, documentation URL), same CLI commands and flags.
- The API is read-only. Don't add methods that write, and don't add an API key option; none exists.
- Response types mirror `components.schemas` in the site's `/openapi.json`. Update the JavaScript, Python and Go types when it changes; Ruby returns plain hashes.
- No runtime dependencies: `fetch` in JavaScript, `urllib` in Python, `net/http` in Go, `net/http` in Ruby.
- Bump the version in `js/package.json` and `js/src/index.ts` (`VERSION`), or `python/pyproject.toml` and `python/src/answeringservicecare/client.py` (`__version__`), or `go/answeringservicecare.go` (`Version`) and the `go/vX.Y.Z` release tag, or `ruby/lib/answeringservicecare/version.rb`, together. Tests check they match.
