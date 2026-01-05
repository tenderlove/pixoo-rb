require "minitest/autorun"
require "pixoo"

module Pixoo
  class ImageBufferTest < Minitest::Test
    FIXTURES_FOLDER = File.expand_path File.join(File.dirname(__FILE__), "fixtures")
    POOCHAN_PNG = File.join FIXTURES_FOLDER, "poochan.png"
    POOCHAN100_JPG = File.join FIXTURES_FOLDER, "poochan_q100.jpg"
    POOCHAN95_JPG = File.join FIXTURES_FOLDER, "poochan_q95.jpg"
    POOCHAN50_JPG = File.join FIXTURES_FOLDER, "poochan_q50.jpg"

    def test_set_get_pixel
      buffer = Pixoo::ImageBuffer.new 64
      buffer.set_pixel 0, 0, 15, 20, 35
      assert_equal([15, 20, 35], buffer.get_pixel(0, 0))

      buffer = Pixoo::ImageBuffer.new 64
      buffer.set_pixel 5, 5, 15, 20, 35
      assert_equal([15, 20, 35], buffer.get_pixel(5, 5))

      buffer = Pixoo::ImageBuffer.new 64
      buffer.set_pixel 63, 63, 15, 20, 35
      assert_equal([15, 20, 35], buffer.get_pixel(63, 63))
    end

    def test_pixel_out_of_bounds
      buffer = Pixoo::ImageBuffer.new 64
      assert_raises ArgumentError do
        buffer.set_pixel 64, 5, 15, 20, 35
      end

      assert_raises ArgumentError do
        buffer.set_pixel 5, 64, 15, 20, 35
      end

      assert_raises ArgumentError do
        buffer.get_pixel 5, 64
      end

      assert_raises ArgumentError do
        buffer.get_pixel 64, 5
      end
    end

    def test_jpg_conversion
      ib = Pixoo::ImageBuffer.from_png POOCHAN_PNG
      data = ib.to_jpeg(quality: 100)
      assert_equal File.binread(POOCHAN100_JPG), data
      data = ib.to_jpeg(quality: 95)
      assert_equal File.binread(POOCHAN95_JPG), data
      data = ib.to_jpeg(quality: 50)
      assert_equal File.binread(POOCHAN50_JPG), data
    end
  end
end
