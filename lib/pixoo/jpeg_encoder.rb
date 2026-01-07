# frozen_string_literal: true

module Pixoo
  class JpegEncoder
    # JPEG markers
    SOI  = 0xFFD8  # Start of Image
    APP0 = 0xFFE0  # JFIF marker
    DQT  = 0xFFDB  # Define Quantization Table
    SOF0 = 0xFFC0  # Start of Frame (Baseline DCT)
    DHT  = 0xFFC4  # Define Huffman Table
    SOS  = 0xFFDA  # Start of Scan
    EOI  = 0xFFD9  # End of Image

    # Standard JPEG luminance quantization table
    LUMINANCE_QUANT = [
      16, 11, 10, 16,  24,  40,  51,  61,
      12, 12, 14, 19,  26,  58,  60,  55,
      14, 13, 16, 24,  40,  57,  69,  56,
      14, 17, 22, 29,  51,  87,  80,  62,
      18, 22, 37, 56,  68, 109, 103,  77,
      24, 35, 55, 64,  81, 104, 113,  92,
      49, 64, 78, 87, 103, 121, 120, 101,
      72, 92, 95, 98, 112, 100, 103,  99
    ].freeze

    # Standard JPEG chrominance quantization table
    CHROMINANCE_QUANT = [
      17, 18, 24, 47, 99, 99, 99, 99,
      18, 21, 26, 66, 99, 99, 99, 99,
      24, 26, 56, 99, 99, 99, 99, 99,
      47, 66, 99, 99, 99, 99, 99, 99,
      99, 99, 99, 99, 99, 99, 99, 99,
      99, 99, 99, 99, 99, 99, 99, 99,
      99, 99, 99, 99, 99, 99, 99, 99,
      99, 99, 99, 99, 99, 99, 99, 99
    ].freeze

    # Zigzag order for 8x8 blocks
    ZIGZAG = [
       0,  1,  8, 16,  9,  2,  3, 10,
      17, 24, 32, 25, 18, 11,  4,  5,
      12, 19, 26, 33, 40, 48, 41, 34,
      27, 20, 13,  6,  7, 14, 21, 28,
      35, 42, 49, 56, 57, 50, 43, 36,
      29, 22, 15, 23, 30, 37, 44, 51,
      58, 59, 52, 45, 38, 31, 39, 46,
      53, 60, 61, 54, 47, 55, 62, 63
    ].freeze

    # Standard Huffman tables for DC coefficients (luminance)
    DC_LUMINANCE_BITS = [0, 0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0].freeze
    DC_LUMINANCE_VALUES = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].freeze

    # Standard Huffman tables for AC coefficients (luminance)
    AC_LUMINANCE_BITS = [0, 0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 125].freeze
    AC_LUMINANCE_VALUES = [
      0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12,
      0x21, 0x31, 0x41, 0x06, 0x13, 0x51, 0x61, 0x07,
      0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xa1, 0x08,
      0x23, 0x42, 0xb1, 0xc1, 0x15, 0x52, 0xd1, 0xf0,
      0x24, 0x33, 0x62, 0x72, 0x82, 0x09, 0x0a, 0x16,
      0x17, 0x18, 0x19, 0x1a, 0x25, 0x26, 0x27, 0x28,
      0x29, 0x2a, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39,
      0x3a, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49,
      0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
      0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69,
      0x6a, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78, 0x79,
      0x7a, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
      0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98,
      0x99, 0x9a, 0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7,
      0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6,
      0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5,
      0xc6, 0xc7, 0xc8, 0xc9, 0xca, 0xd2, 0xd3, 0xd4,
      0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda, 0xe1, 0xe2,
      0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea,
      0xf1, 0xf2, 0xf3, 0xf4, 0xf5, 0xf6, 0xf7, 0xf8,
      0xf9, 0xfa
    ].freeze

    # Standard Huffman tables for DC coefficients (chrominance)
    DC_CHROMINANCE_BITS = [0, 0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0].freeze
    DC_CHROMINANCE_VALUES = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].freeze

    # Standard Huffman tables for AC coefficients (chrominance)
    AC_CHROMINANCE_BITS = [0, 0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77].freeze
    AC_CHROMINANCE_VALUES = [
      0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21,
      0x31, 0x06, 0x12, 0x41, 0x51, 0x07, 0x61, 0x71,
      0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91,
      0xa1, 0xb1, 0xc1, 0x09, 0x23, 0x33, 0x52, 0xf0,
      0x15, 0x62, 0x72, 0xd1, 0x0a, 0x16, 0x24, 0x34,
      0xe1, 0x25, 0xf1, 0x17, 0x18, 0x19, 0x1a, 0x26,
      0x27, 0x28, 0x29, 0x2a, 0x35, 0x36, 0x37, 0x38,
      0x39, 0x3a, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48,
      0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58,
      0x59, 0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68,
      0x69, 0x6a, 0x73, 0x74, 0x75, 0x76, 0x77, 0x78,
      0x79, 0x7a, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87,
      0x88, 0x89, 0x8a, 0x92, 0x93, 0x94, 0x95, 0x96,
      0x97, 0x98, 0x99, 0x9a, 0xa2, 0xa3, 0xa4, 0xa5,
      0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4,
      0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3,
      0xc4, 0xc5, 0xc6, 0xc7, 0xc8, 0xc9, 0xca, 0xd2,
      0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda,
      0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9,
      0xea, 0xf2, 0xf3, 0xf4, 0xf5, 0xf6, 0xf7, 0xf8,
      0xf9, 0xfa
    ].freeze

    # Pre-computed cosine values for DCT
    # COS_TABLE[i][j] = cos((2*i + 1) * j * PI / 16)
    COS_TABLE = Array.new(8) do |i|
      Array.new(8) { |j| Math.cos((2 * i + 1) * j * Math::PI / 16.0) }
    end.freeze

    # Pre-computed scaling factors for DCT
    DCT_SCALE = [1.0 / Math.sqrt(2)] + [1.0] * 7
    DCT_SCALE.freeze

    # AAN DCT constants (based on Nayuki's implementation)
    # C[i] = cos(pi/16 * i)
    AAN_C = (0..7).map { |i| Math.cos(Math::PI / 16.0 * i) }.freeze

    # S[i] = scaling factors for DCT output
    # S[0] = 1/(2*sqrt(2)), S[i] = 1/(4*C[i]) for i > 0
    AAN_S = [1.0 / (2.0 * Math.sqrt(2.0))] +
            (1..7).map { |i| 1.0 / (4.0 * AAN_C[i]) }
    AAN_S.freeze

    # A[] = rotation constants used in butterfly operations
    AAN_A = [
      nil,
      AAN_C[4],              # A[1]
      AAN_C[2] - AAN_C[6],   # A[2]
      AAN_C[4],              # A[3]
      AAN_C[6] + AAN_C[2],   # A[4]
      AAN_C[6]               # A[5]
    ].freeze

    # Pre-compute 2D scaling: S[row] * S[col] for all 64 coefficients
    AAN_SCALE_2D = Array.new(64) do |i|
      row = i / 8
      col = i % 8
      AAN_S[row] * AAN_S[col]
    end.freeze

    def initialize quality = 75
      @quality = quality.clamp(1, 100)
      @y_quant = scale_quantization_table(LUMINANCE_QUANT, @quality)
      @c_quant = scale_quantization_table(CHROMINANCE_QUANT, @quality)

      # Build Huffman tables
      @y_dc_huffman = STANDARD_Y_DC_HUFFMAN
      @y_ac_huffman = STANDARD_Y_AC_HUFFMAN
      @c_dc_huffman = STANDARD_C_DC_HUFFMAN
      @c_ac_huffman = STANDARD_C_AC_HUFFMAN
    end

    def encode image_buffer
      width = image_buffer.size
      height = image_buffer.size

      # Convert RGB to YCbCr
      y_channel, cb_channel, cr_channel = rgb_to_ycbcr(image_buffer)

      # Process in 8x8 blocks
      blocks_wide = (width + 7) / 8
      blocks_high = (height + 7) / 8

      # Encode blocks
      bitstream = BitWriter.new
      y_dc_prev = 0
      cb_dc_prev = 0
      cr_dc_prev = 0

      blocks_high.times do |block_y|
        blocks_wide.times do |block_x|
          # Process Y block
          y_block = extract_block(y_channel, width, height, block_x, block_y)
          y_dc_prev = encode_block(y_block, @y_quant, @y_dc_huffman.table, @y_ac_huffman.table, y_dc_prev, bitstream)

          # Process Cb block
          cb_block = extract_block(cb_channel, width, height, block_x, block_y)
          cb_dc_prev = encode_block(cb_block, @c_quant, @c_dc_huffman.table, @c_ac_huffman.table, cb_dc_prev, bitstream)

          # Process Cr block
          cr_block = extract_block(cr_channel, width, height, block_x, block_y)
          cr_dc_prev = encode_block(cr_block, @c_quant, @c_dc_huffman.table, @c_ac_huffman.table, cr_dc_prev, bitstream)
        end
      end

      bitstream.flush

      # Build JPEG file
      build_jpeg(width, height, bitstream.data)
    end

    private

    def scale_quantization_table base_table, quality
      scale = if quality < 50
        5000 / quality
      else
        200 - (quality * 2)
      end

      base_table.map do |val|
        scaled = (val * scale + 50) / 100
        scaled.clamp(1, 255)
      end
    end

    class HuffmanTable
      attr_reader :encoded, :table

      def initialize table, encoded
        @table = table
        @encoded = encoded
        freeze
      end
    end

    def self.build_huffman_table table_class, table_id, bits, values
      huffman = []
      code = 0
      value_index = 0

      bits.each_with_index do |count, length|
        next if length == 0

        if count > 0
          count.times do
            val = values[value_index]
            huffman[val] = { code: code, length: length }
            code += 1
            value_index += 1
          end
        end

        code <<= 1
      end

      HuffmanTable.new(huffman.freeze, build_dht(table_class, table_id, bits, values))
    end

    def self.build_dht table_class, table_id, bits, values
      data = [(table_class << 4) | table_id].pack('C')
      data << bits[1..-1].pack('C16')  # Skip first element (always 0)
      data << values.pack('C*')

      ([DHT, data.bytesize + 2].pack('nn') + data).freeze
    end

    STANDARD_Y_DC_HUFFMAN = build_huffman_table(0, 0, DC_LUMINANCE_BITS, DC_LUMINANCE_VALUES)
    STANDARD_Y_AC_HUFFMAN = build_huffman_table(1, 0, AC_LUMINANCE_BITS, AC_LUMINANCE_VALUES)
    STANDARD_C_DC_HUFFMAN = build_huffman_table(0, 1, DC_CHROMINANCE_BITS, DC_CHROMINANCE_VALUES)
    STANDARD_C_AC_HUFFMAN = build_huffman_table(1, 1, AC_CHROMINANCE_BITS, AC_CHROMINANCE_VALUES)

    def rgb_to_ycbcr image_buffer
      size = image_buffer.size
      pixels = size * size

      y_channel = Array.new(pixels)
      cb_channel = Array.new(pixels)
      cr_channel = Array.new(pixels)

      size.times do |row|
        size.times do |col|
          bytes = image_buffer.get_pixel_buf(row, col)
          r = bytes.getbyte(0)
          g = bytes.getbyte(1)
          b = bytes.getbyte(2)

          # Convert to YCbCr
          y  =  0.299    * r + 0.587    * g + 0.114    * b
          cb = -0.168736 * r - 0.331264 * g + 0.5      * b + 128
          cr =  0.5      * r - 0.418688 * g - 0.081312 * b + 128

          idx = row * size + col
          y_channel[idx] = y.round
          cb_channel[idx] = cb.round
          cr_channel[idx] = cr.round
        end
      end

      [y_channel, cb_channel, cr_channel]
    end

    def extract_block channel, width, height, block_x, block_y
      block = Array.new(64, 0)

      8.times do |y|
        pixel_y = block_y * 8 + y

        8.times do |x|
          pixel_x = block_x * 8 + x

          if pixel_x < width && pixel_y < height
            idx = pixel_y * width + pixel_x
            block[y * 8 + x] = channel[idx] - 128  # Level shift
          end
        end
      end

      block.freeze
    end

    def dct block
      # AAN (Arai-Agui-Nakajima) fast DCT algorithm
      # Based on Nayuki's implementation

      # Apply 1D AAN DCT to each row (unscaled)
      temp = Array.new(64, 0.0)
      8.times do |i|
        offset = i * 8
        aan_dct_1d(block, offset, temp, offset)
      end

      # Apply 1D AAN DCT to each column (with 2D scaling)
      result = Array.new(64, 0.0)
      8.times do |col|
        aan_dct_1d_col(temp, col, result, col)
      end

      result
    end

    def aan_dct_1d(input, in_off, output, out_off)
      # 1D AAN DCT (Nayuki's algorithm, unscaled)
      v0 = input[in_off + 0] + input[in_off + 7]
      v1 = input[in_off + 1] + input[in_off + 6]
      v2 = input[in_off + 2] + input[in_off + 5]
      v3 = input[in_off + 3] + input[in_off + 4]
      v4 = input[in_off + 3] - input[in_off + 4]
      v5 = input[in_off + 2] - input[in_off + 5]
      v6 = input[in_off + 1] - input[in_off + 6]
      v7 = input[in_off + 0] - input[in_off + 7]

      v8 = v0 + v3
      v9 = v1 + v2
      v10 = v1 - v2
      v11 = v0 - v3
      v12 = -v4 - v5
      v13 = (v5 + v6) * AAN_A[3]
      v14 = v6 + v7

      v15 = v8 + v9
      v16 = v8 - v9
      v17 = (v10 + v11) * AAN_A[1]
      v18 = (v12 + v14) * AAN_A[5]

      v19 = -v12 * AAN_A[2] - v18
      v20 = v14 * AAN_A[4] - v18

      v21 = v17 + v11
      v22 = v11 - v17
      v23 = v13 + v7
      v24 = v7 - v13

      v25 = v19 + v24
      v26 = v23 + v20
      v27 = v23 - v20
      v28 = v24 - v19

      output[out_off + 0] = v15
      output[out_off + 1] = v26
      output[out_off + 2] = v21
      output[out_off + 3] = v28
      output[out_off + 4] = v16
      output[out_off + 5] = v25
      output[out_off + 6] = v22
      output[out_off + 7] = v27
    end

    def aan_dct_1d_col(input, col, output, out_col)
      # 1D AAN DCT on columns with 2D scaling
      v0 = input[0 * 8 + col] + input[7 * 8 + col]
      v1 = input[1 * 8 + col] + input[6 * 8 + col]
      v2 = input[2 * 8 + col] + input[5 * 8 + col]
      v3 = input[3 * 8 + col] + input[4 * 8 + col]
      v4 = input[3 * 8 + col] - input[4 * 8 + col]
      v5 = input[2 * 8 + col] - input[5 * 8 + col]
      v6 = input[1 * 8 + col] - input[6 * 8 + col]
      v7 = input[0 * 8 + col] - input[7 * 8 + col]

      v8 = v0 + v3
      v9 = v1 + v2
      v10 = v1 - v2
      v11 = v0 - v3
      v12 = -v4 - v5
      v13 = (v5 + v6) * AAN_A[3]
      v14 = v6 + v7

      v15 = v8 + v9
      v16 = v8 - v9
      v17 = (v10 + v11) * AAN_A[1]
      v18 = (v12 + v14) * AAN_A[5]

      v19 = -v12 * AAN_A[2] - v18
      v20 = v14 * AAN_A[4] - v18

      v21 = v17 + v11
      v22 = v11 - v17
      v23 = v13 + v7
      v24 = v7 - v13

      v25 = v19 + v24
      v26 = v23 + v20
      v27 = v23 - v20
      v28 = v24 - v19

      # Apply 2D scaling: S[row] * S[col]
      output[0 * 8 + out_col] = v15 * AAN_SCALE_2D[0 * 8 + out_col]
      output[1 * 8 + out_col] = v26 * AAN_SCALE_2D[1 * 8 + out_col]
      output[2 * 8 + out_col] = v21 * AAN_SCALE_2D[2 * 8 + out_col]
      output[3 * 8 + out_col] = v28 * AAN_SCALE_2D[3 * 8 + out_col]
      output[4 * 8 + out_col] = v16 * AAN_SCALE_2D[4 * 8 + out_col]
      output[5 * 8 + out_col] = v25 * AAN_SCALE_2D[5 * 8 + out_col]
      output[6 * 8 + out_col] = v22 * AAN_SCALE_2D[6 * 8 + out_col]
      output[7 * 8 + out_col] = v27 * AAN_SCALE_2D[7 * 8 + out_col]
    end

    def quantize dct_block, quant_table
      dct_block.each_with_index.map do |coef, i|
        (coef / quant_table[i]).round
      end
    end

    def zigzag_reorder block
      ZIGZAG.map { |i| block[i] }
    end

    def encode_block block, quant_table, dc_huffman, ac_huffman, dc_prev, bitstream
      # DCT
      dct_coeffs = dct(block)

      # Quantize
      quantized = quantize(dct_coeffs, quant_table)

      # Zigzag reorder
      zigzag = zigzag_reorder(quantized)

      # Encode DC coefficient (differential)
      dc = zigzag[0]
      diff = dc - dc_prev
      encode_dc(diff, dc_huffman, bitstream)

      # Encode AC coefficients
      encode_ac(zigzag, ac_huffman, bitstream)

      dc  # Return DC for next block
    end

    def encode_dc diff, huffman, bitstream
      category = get_category(diff)

      if category > 0
        code_info = huffman[category]
        bitstream.write_bits(code_info[:code], code_info[:length])

        # Write magnitude - for negative values, use JPEG standard encoding
        mag = diff > 0 ? diff : (1 << category) + diff - 1
        bitstream.write_bits(mag, category)
      else
        # DC coefficient is 0
        code_info = huffman[0]
        bitstream.write_bits(code_info[:code], code_info[:length])
      end
    end

    def encode_ac zigzag, huffman, bitstream
      run_length = 0

      i = 1
      len = zigzag.length
      only_zero = true
      while i < len
        coef = zigzag[i]
        if coef == 0
          run_length += 1

          # Handle runs of 16 zeros
          if run_length == 16
            code_info = huffman[0xF0]  # ZRL symbol
            bitstream.write_bits(code_info[:code], code_info[:length])
            run_length = 0
          end
        else
          only_zero = false
          # Encode any preceding zeros
          while run_length > 15
            code_info = huffman[0xF0]
            bitstream.write_bits(code_info[:code], code_info[:length])
            run_length -= 16
          end

          category = get_category(coef)
          symbol = (run_length << 4) | category

          code_info = huffman[symbol]
          bitstream.write_bits(code_info[:code], code_info[:length])

          # Write magnitude - for negative values, use JPEG standard encoding
          mag = coef > 0 ? coef : (1 << category) + coef - 1
          bitstream.write_bits(mag, category)

          run_length = 0
        end
        i += 1
      end

      # End of block
      if run_length > 0 || only_zero
        code_info = huffman[0x00]  # EOB symbol
        bitstream.write_bits(code_info[:code], code_info[:length])
      end
    end

    def get_category value
      abs_val = value.abs
      return 0 if abs_val == 0

      category = 0
      temp = abs_val
      while temp > 0
        temp >>= 1
        category += 1
      end
      category
    end

    def build_jpeg width, height, scan_data
      # SOI
      output = [SOI].pack('n')

      # APP0 (JFIF)
      output << build_app0

      # DQT (quantization tables)
      build_dqt(0, @y_quant, output)
      build_dqt(1, @c_quant, output)

      # SOF0 (Start of Frame)
      build_sof0(width, height, output)

      # DHT (Huffman tables)
      output << @y_dc_huffman.encoded
      output << @y_ac_huffman.encoded
      output << @c_dc_huffman.encoded
      output << @c_ac_huffman.encoded

      # SOS (Start of Scan)
      output << build_sos

      # Scan data
      output << scan_data

      # EOI
      output << [EOI].pack('n')

      output
    end

    JFIF = begin
      data = "JFIF\0".b
      data << [1, 1].pack('C2')  # Version 1.1
      data << [0].pack('C')       # Density units (0 = no units)
      data << [1, 1].pack('n2')   # X and Y density
      data << [0, 0].pack('C2')   # Thumbnail dimensions

      ([APP0, data.bytesize + 2].pack('nn') + data).freeze
    end

    def build_app0
      JFIF
    end

    def build_dqt table_id, quant_table, buff
      [ DQT, 67, table_id ].pack('nnC', buffer: buff)
      quant_table.pack('C64', buffer: buff)
    end

    def build_sof0 width, height, buff
      [
        SOF0,
        17, # size
        8, # Precision
        height,
        width,
        3, # number of components
        1, 0x11, 0, # Y Component: ID, sampling, quant table
        2, 0x11, 1, # Cb Component: ID, sampling, quant table
        3, 0x11, 1, # Cr Component: ID, sampling, quant table
      ].pack('nnCn2CC3C3C3', buffer: buff)
    end

    def build_sos
      data = [
        3,        # Number of components
        1, 0x00,  # Y Component ID, DC/AC table
        2, 0x11,  # Cb component
        3, 0x11,  # Cr component
        0, 63, 0  # Spectral selection start/end, successive approximation
      ].pack('C10')

      [SOS, data.bytesize + 2].pack('nn') + data
    end

    class BitWriter
      attr_reader :data

      def initialize
        @data = "".b
        @buffer = 0
        @buffer_length = 0
      end

      def write_bits value, length
        value &= (1 << length) - 1  # Mask to length bits

        @buffer = (@buffer << length) | value
        @buffer_length += length

        while @buffer_length >= 8
          @buffer_length -= 8
          byte = (@buffer >> @buffer_length) & 0xFF

          @data << byte

          # Byte stuffing: if byte is 0xFF, insert 0x00
          @data << 0x00 if byte == 0xFF
        end
      end

      def flush
        if @buffer_length > 0
          @buffer <<= (8 - @buffer_length)
          byte = @buffer & 0xFF
          @data << byte
          @data << 0x00 if byte == 0xFF
        end
      end
    end
  end
end
