# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "pixoo"
  spec.version = "1.0.0"
  spec.authors = ["Aaron Patterson"]
  spec.email = "tenderlove@ruby-lang.org"

  spec.summary = "A Ruby client for Pixoo displays"
  spec.description = "This is just a Ruby client for Pixoo displays"
  spec.homepage = "https://github.com/tenderlove/pixoo-rb"
  spec.license = "Apache-2.0"

  spec.files       = `git ls-files -z`.split("\x0")
  spec.test_files  = spec.files.grep(%r{^test/})

  spec.required_ruby_version = ">= 3.0.0"

  spec.add_dependency "base64", ">= 0.3.0"
  spec.add_dependency "json", ">= 2.18.0"
  spec.add_dependency "net-http", ">= 0.9.1"
  spec.add_dependency "zlib", ">= 3.2.2"

  # Development dependencies
  spec.add_development_dependency "minitest", "~> 5.0"
  spec.add_development_dependency "rake", "~> 13.0"
end
