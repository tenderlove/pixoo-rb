require "zlib"

module Pixoo
  class ImageBuffer
    PNG_SIGNATURE = [137, 80, 78, 71, 13, 10, 26, 10].pack('C*')
    private_constant :PNG_SIGNATURE

    IHDR = Struct.new(:width, :height, :bit_depth, :color_type)
    private_constant :IHDR

    def self.from_png filename
      File.open(filename, "rb") { |f| parse_png f }
    end

    def self.parse_png file
      # Check PNG signature
      sig = file.read(8)
      raise "Not a PNG file" unless sig == PNG_SIGNATURE

      # Read chunks
      idat_data = "".b

      ihdr = nil

      loop do
        length = file.read(4).unpack1('N')  # Big-endian 32-bit
        type = file.read(4)
        data = file.read(length)
        file.read(4)  # We ignore CRC validation

        case type
        when 'IHDR'
          ihdr = parse_ihdr(data)
        when 'IDAT'
          idat_data << data
        when 'IEND'
          break
        end
      end

      if ihdr.height != 64 && ihdr.width != 64
        raise "unsupported size height: #{ihdr.height} #{ihdr.width}"
      end

      # Decompress and unfilter
      buffer = decompress_and_unfilter(ihdr, idat_data)
      new(ihdr.height, buffer)
    end
    private_class_method :parse_png

    def self.parse_ihdr(data)
      width, height, bit_depth, color_type = data.unpack('NNC2')

      # Only support bit depth 8
      raise "Only bit depth 8 supported" unless bit_depth == 8

      # Only support RGB (2) and RGBA (6)
      raise "Only RGB/RGBA supported" unless [2, 6].include?(color_type)

      # Check compression, filter, interlace (should be 0, 0, 0)
      compression, filter, interlace = data.unpack('@10C3')
      raise "Unsupported compression" unless compression == 0
      raise "Unsupported filter method" unless filter == 0
      raise "Interlacing not supported" unless interlace == 0

      IHDR.new(width, height, bit_depth, color_type)
    end
    private_class_method :parse_ihdr

    def self.decompress_and_unfilter ihdr, idat_data
      output_buffer = "".b

      # Decompress with zlib
      raw_data = Zlib::Inflate.inflate(idat_data)

      # Calculate bytes per pixel
      bytes_per_pixel = ihdr.color_type == 2 ? 3 : 4  # RGB = 3, RGBA = 4
      scanline_length = ihdr.width * bytes_per_pixel

      # Unfilter each scanline
      previous_scanline = "\0".b * scanline_length
      pos = 0

      ihdr.height.times do
        filter_type = raw_data.getbyte(pos)
        pos += 1

        current_scanline = raw_data.byteslice(pos, scanline_length)

        pos += scanline_length

        # Unfilter the scanline
        unfiltered = unfilter_scanline(filter_type, current_scanline,
          previous_scanline, bytes_per_pixel)

        (unfiltered.bytesize / bytes_per_pixel).times do |i|
          # We don't care about the `a` channel
          output_buffer << unfiltered.byteslice(i * bytes_per_pixel, 3)
        end

        previous_scanline = unfiltered
      end

      output_buffer
    end
    private_class_method :decompress_and_unfilter

    def self.unfilter_scanline filter_type, current, previous, bpp
      result = "\0".b * current.bytesize

      current.bytesize.times do |i|
        a = i >= bpp ? result.getbyte(i - bpp) : 0
        b = previous.getbyte(i)
        c = i >= bpp ? previous.getbyte(i - bpp) : 0

        byte = current.getbyte(i)
        newbyte = case filter_type
        when 0  # None
          byte
        when 1  # Sub
          (byte + a) & 0xFF
        when 2  # Up
          (byte + b) & 0xFF
        when 3  # Average
          (byte + ((a + b) / 2).floor) & 0xFF
        when 4  # Paeth
          (byte + paeth_predictor(a, b, c)) & 0xFF
        else
          raise "Unknown filter type: #{filter_type}"
        end

        result.setbyte(i, newbyte)
      end

      result
    end
    private_class_method :unfilter_scanline

    def self.paeth_predictor a, b, c
      p = a + b - c
      pa = (p - a).abs
      pb = (p - b).abs
      pc = (p - c).abs

      if pa <= pb && pa <= pc
        a
      elsif pb <= pc
        b
      else
        c
      end
    end
    private_class_method :paeth_predictor

    attr_reader :size, :speed

    def initialize size, buffer = "\0".b * (size * size * 3), speed: 100
      raise "wrong buffer" unless buffer.bytesize == (size * size * 3)
      @size = size
      @speed = speed
      @buffer = buffer
    end

    def set_pixel row, column, r, g, b
      raise ArgumentError if row > (@size - 1) || column > (@size - 1)

      row_offset = row * (@size * 3)
      offset = row_offset + (3 * column)
      @buffer.setbyte(offset, r)
      @buffer.setbyte(offset + 1, g)
      @buffer.setbyte(offset + 2, b)
    end

    def get_pixel row, column
      raise ArgumentError if row > (@size - 1) || column > (@size - 1)

      row_offset = row * (@size * 3)
      byte_offset = 3 * column
      @buffer.unpack("CCC", offset: row_offset + byte_offset)
    end

    def get_pixel_buf row, column
      raise ArgumentError if row > (@size - 1) || column > (@size - 1)

      row_offset = row * (@size * 3)
      byte_offset = 3 * column
      @buffer.byteslice(row_offset + byte_offset, 3)
    end

    def encoded_data
      Base64.strict_encode64 @buffer
    end

    def jpeg_encoding
      Base64.strict_encode64 to_jpeg(quality: 100)
    end

    def to_jpeg quality: 75
      encoder = Pixoo::JpegEncoder.new(quality)
      encoder.encode(self)
    end

    def save_jpeg filename, quality: 75
      jpeg_data = to_jpeg(quality: quality)
      File.binwrite(filename, jpeg_data)
    end

    def to_gif bits_per_pixel: 8
      encoder = Pixoo::GifEncoder.new(bits_per_pixel: bits_per_pixel)
      encoder.encode(self)
    end

    def save_gif filename, bits_per_pixel: 8
      gif_data = to_gif(bits_per_pixel: bits_per_pixel)
      File.binwrite(filename, gif_data)
    end
  end
end
