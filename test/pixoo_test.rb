require "minitest/autorun"
require "pixoo"

module Pixoo
  class ImageBufferTest < Minitest::Test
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
  end
end
