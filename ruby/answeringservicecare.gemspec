# frozen_string_literal: true

require_relative 'lib/answeringservicecare/version'

Gem::Specification.new do |spec|
  spec.name = 'answeringservicecare'
  spec.version = AnsweringServiceCare::VERSION
  spec.summary = 'Official client and CLI for the Answering Service Care public API'
  spec.description = 'Official client and CLI for the Answering Service Care public API: company details, services, plan pricing, and site search. No API key needed.'
  spec.authors = ['Answering Service Care']
  spec.email = ['sales@answeringservicecare.com']
  spec.license = 'MIT'
  spec.homepage = 'https://answeringservicecare.com'
  spec.required_ruby_version = '>= 2.7'
  spec.metadata = {
    'homepage_uri' => spec.homepage,
    'documentation_uri' => 'https://answeringservicecare.com/developers/',
    'source_code_uri' => 'https://github.com/Answering-Service-Care/sdk/tree/main/ruby',
    'bug_tracker_uri' => 'https://github.com/Answering-Service-Care/sdk/issues',
    'rubygems_mfa_required' => 'true'
  }
  spec.files = Dir.chdir(__dir__) { Dir['lib/**/*.rb', 'exe/*', 'README.md', 'LICENSE'] }
  spec.bindir = 'exe'
  spec.executables = ['answeringservicecare']
  spec.require_paths = ['lib']
end
