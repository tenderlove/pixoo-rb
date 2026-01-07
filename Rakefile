require "rake/testtask"
require "bundler"
Bundler::GemHelper.install_tasks

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
  t.warning = true
end

task :default => :test

desc "Regenerate JPEG test fixtures"
task :regenerate_fixtures do
  $LOAD_PATH << File.join(__dir__, "lib")
  require "pixoo"

  fixtures_dir = File.join(__dir__, "test", "fixtures")
  png_file = File.join(fixtures_dir, "poochan.png")

  ib = Pixoo::ImageBuffer.from_png(png_file)

  [100, 95, 50].each do |quality|
    output_file = File.join(fixtures_dir, "poochan_q#{quality}.jpg")
    data = ib.to_jpeg(quality: quality)
    File.binwrite(output_file, data)
    puts "Generated poochan_q#{quality}.jpg: #{data.bytesize} bytes"
  end

  puts "\nFixtures regenerated successfully"
end
