# frozen_string_literal: true

module Pixoo
  class GifEncoder
    GIF_SIGNATURE = "GIF89a"

    def initialize(bits_per_pixel: 8)
      @bits_per_pixel = bits_per_pixel.clamp(2, 8)
      @color_table_size = 1 << @bits_per_pixel
    end

    def encode(image_buffer)
      width = image_buffer.size
      height = image_buffer.size

      # Extract RGB pixels and build color palette
      pixels = extract_pixels(image_buffer)
      palette, indexed_pixels = quantize_colors(pixels, @color_table_size)

      # Build GIF file
      build_gif(width, height, palette, indexed_pixels)
    end

    private

    def extract_pixels(image_buffer)
      size = image_buffer.size
      pixels = []

      size.times do |row|
        size.times do |col|
          r, g, b = image_buffer.get_pixel(row, col)
          pixels << [r, g, b]
        end
      end

      pixels
    end

    def quantize_colors(pixels, max_colors)
      # Use median cut algorithm for color quantization
      palette = median_cut_quantize(pixels, max_colors)

      # Pad palette to power of 2
      while palette.size < max_colors
        palette << [0, 0, 0]
      end

      # Map each pixel to nearest palette color
      indexed_pixels = pixels.map { |pixel| nearest_color_index(pixel, palette) }

      [palette, indexed_pixels]
    end

    def median_cut_quantize(pixels, max_colors)
      # Start with all pixels in one bucket
      buckets = [pixels.dup]

      # Repeatedly split the bucket with the largest range
      while buckets.size < max_colors
        # Find bucket with largest range
        largest_bucket = nil
        largest_range = -1
        split_channel = 0

        buckets.each do |bucket|
          next if bucket.size <= 1

          # Calculate range for each channel
          3.times do |ch|
            values = bucket.map { |p| p[ch] }
            range = values.max - values.min

            if range > largest_range
              largest_range = range
              largest_bucket = bucket
              split_channel = ch
            end
          end
        end

        break if largest_bucket.nil? || largest_range == 0

        # Split the bucket at median
        sorted = largest_bucket.sort_by { |p| p[split_channel] }
        median_idx = sorted.size / 2

        buckets.delete(largest_bucket)
        buckets << sorted[0...median_idx]
        buckets << sorted[median_idx..-1]
      end

      # Calculate average color for each bucket
      buckets.map do |bucket|
        next [0, 0, 0] if bucket.empty?

        r_avg = bucket.sum { |p| p[0] } / bucket.size
        g_avg = bucket.sum { |p| p[1] } / bucket.size
        b_avg = bucket.sum { |p| p[2] } / bucket.size
        [r_avg, g_avg, b_avg]
      end
    end

    def nearest_color_index(pixel, palette)
      min_dist = Float::INFINITY
      min_idx = 0

      palette.each_with_index do |pal_color, idx|
        # Euclidean distance in RGB space
        dr = pixel[0] - pal_color[0]
        dg = pixel[1] - pal_color[1]
        db = pixel[2] - pal_color[2]
        dist = dr * dr + dg * dg + db * db

        if dist < min_dist
          min_dist = dist
          min_idx = idx
        end
      end

      min_idx
    end

    def build_gif(width, height, palette, indexed_pixels)
      output = String.new(encoding: 'ASCII-8BIT')

      # Header
      output << GIF_SIGNATURE

      # Logical Screen Descriptor
      output << build_logical_screen_descriptor(width, height)

      # Global Color Table
      output << build_color_table(palette)

      # Graphics Control Extension (optional, for transparency/delay)
      # Skipping for now

      # Image Descriptor
      output << build_image_descriptor(width, height)

      # Image Data (LZW compressed)
      output << lzw_encode(indexed_pixels, @bits_per_pixel)

      # Trailer
      output << "\x3B"

      output
    end

    def build_logical_screen_descriptor(width, height)
      # Packed field: Global Color Table Flag (1), Color Resolution (3), Sort Flag (1), Size of Global Color Table (3)
      # Global Color Table Flag = 1 (we have a color table)
      # Color Resolution = @bits_per_pixel - 1 (bits per color minus 1)
      # Sort Flag = 0 (not sorted)
      # Size of Global Color Table = @bits_per_pixel - 1 (2^(n+1) entries)
      packed = 0x80 | ((@bits_per_pixel - 1) << 4) | (@bits_per_pixel - 1)

      descriptor = String.new(encoding: 'ASCII-8BIT')
      descriptor << [width].pack('v')           # Canvas width (little-endian)
      descriptor << [height].pack('v')          # Canvas height (little-endian)
      descriptor << [packed].pack('C')          # Packed fields
      descriptor << [0].pack('C')               # Background color index
      descriptor << [0].pack('C')               # Pixel aspect ratio (0 = not specified)

      descriptor
    end

    def build_color_table(palette)
      table = String.new(encoding: 'ASCII-8BIT')

      palette.each do |r, g, b|
        table << [r, g, b].pack('C3')
      end

      table
    end

    def build_image_descriptor(width, height)
      descriptor = String.new(encoding: 'ASCII-8BIT')
      descriptor << "\x2C"                      # Image separator
      descriptor << [0].pack('v')               # Image left position
      descriptor << [0].pack('v')               # Image top position
      descriptor << [width].pack('v')           # Image width
      descriptor << [height].pack('v')          # Image height
      descriptor << [0].pack('C')               # Packed fields (no local color table, no interlace)

      descriptor
    end

    def lzw_encode(indices, min_code_size)
      output = String.new(encoding: 'ASCII-8BIT')

      # LZW minimum code size
      output << [min_code_size].pack('C')

      # Initialize LZW compression
      clear_code = 1 << min_code_size
      end_code = clear_code + 1

      # Initialize code table
      code_table = {}
      (0...clear_code).each { |i| code_table[[i]] = i }

      next_code = end_code + 1
      code_size = min_code_size + 1

      # Bit writer
      bit_buffer = 0
      bit_count = 0
      byte_buffer = String.new(encoding: 'ASCII-8BIT')

      write_code = lambda do |code|
        bit_buffer |= (code << bit_count)
        bit_count += code_size

        while bit_count >= 8
          byte_buffer << [bit_buffer & 0xFF].pack('C')
          bit_buffer >>= 8
          bit_count -= 8

          # Write sub-block when buffer reaches 255 bytes
          if byte_buffer.bytesize >= 255
            output << [255].pack('C')
            output << byte_buffer[0, 255]
            byte_buffer = byte_buffer[255..-1] || String.new(encoding: 'ASCII-8BIT')
          end
        end

        # Increase code size when needed
        if next_code >= (1 << code_size) && code_size < 12
          code_size += 1
        end
      end

      # Write clear code
      write_code.call(clear_code)

      # Compress data
      buffer = [indices[0]]

      indices[1..-1].each do |index|
        test_buffer = buffer + [index]

        if code_table.key?(test_buffer)
          buffer = test_buffer
        else
          # Output code for buffer
          write_code.call(code_table[buffer])

          # Add new code to table (if not full)
          if next_code < 4096
            code_table[test_buffer] = next_code
            next_code += 1
          end

          # Reset buffer
          buffer = [index]
        end
      end

      # Output remaining buffer
      write_code.call(code_table[buffer]) if code_table.key?(buffer)

      # Write end code
      write_code.call(end_code)

      # Flush remaining bits
      if bit_count > 0
        byte_buffer << [bit_buffer & 0xFF].pack('C')
      end

      # Write remaining bytes as sub-block
      unless byte_buffer.empty?
        output << [byte_buffer.bytesize].pack('C')
        output << byte_buffer
      end

      # Write block terminator
      output << "\x00"

      output
    end
  end
end
