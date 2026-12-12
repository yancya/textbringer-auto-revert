# frozen_string_literal: true

require "bundler/gem_tasks"
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
end

task default: :test

# Run real Textbringer in a separate process from the mock-based tests.
task :test do
  ruby "-Ilib", "test/real_buffer.rb"
end
