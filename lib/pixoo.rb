require "net/http"
require "json"
require "base64"

module Pixoo
  class ImageBuffer
    attr_reader :size, :speed

    def initialize size, speed: 100
      @size = size
      @speed = speed
      @buffer = "\0".b * (size * size * 3)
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

    def encoded_data
      Base64.strict_encode64 @buffer
    end
  end

  class Client
    def self.find_all
      http = Net::HTTP.new("app.divoom-gz.com", 443)
      http.use_ssl = true
      response = http.request(Net::HTTP::Post.new("/Device/ReturnSameLANDevice"))
      JSON.parse(response.body)["DeviceList"].map {
        new(_1["DevicePrivateIP"], name: _1["DeviceName"], id: _1["DeviceId"], mac: _1["DeviceMac"])
      }
    end

    attr_reader :ip

    def initialize ip, name: nil, id: nil, mac: nil
      @ip = ip
      @name = name
      @id = id
      @mac = mac
    end

    def settings
      post({ "Command" => "Channel/GetAllConf" })
    end

    def time
      post({ "Command" => "Device/GetDeviceTime" })
    end

    def channel
      post({ "Command" => "Channel/GetIndex" })
    end

    def set_weather_area lat, lon
      post({ "Command" => "Sys/LogAndLat", "Longitude" => lon, "Latitude" => lat })
    end

    def set_brightness number
      raise ArgumentError if number < 0 || number > 100
      post({ "Command" => "Channel/SetBrightness", "Brightness" => number })
    end

    def countdown min, sec, start
      post({ "Command" => "Tools/SetTimer", "Minute" => min, "Second" => sec, "Status" => (start ? 1 : 0) })
    end

    def stopwatch cmd
      number = case cmd
      when :start then 1
      when :stop then 0
      when :reset then 2
      else
        raise ArgumentError
      end
      post({ "Command" => "Tools/SetStopWatch", "Status" => number })
    end

    def scoreboard blue:, red:
      post({ "Command" => "Tools/SetScoreBoard", "BlueScore" => blue, "RedScore" => red })
    end

    def noise status
      number = case status
      when :start then 1
      when :stop then 0
      else
        raise ArgumentError
      end
      post({ "Command" => "Tools/SetNoiseStatus", "NoiseStatus" => status })
    end

    ##
    # Set the channel:
    #
    # 0: Faces
    # 1: Cloud Channel
    # 2: Visualizer
    # 3: Custom
    # 4: Black Screen
    def set_channel number
      raise ArgumentError if number < 0 || number > 4
      post({ "Command" => "Channel/SetIndex", "SelectIndex" => number })
    end

    def select_custom_page number
      raise ArgumentError if number < 0 || number > 2
      post({ "Command" => "Channel/SetCustomPageIndex", "CustomPageIndex" => number })
    end

    def send_animation images, id:
      images.each_with_index do |img, i|
        res = post({ "Command" => "Draw/SendHttpGif",
          "PicNum" => images.length,
          "PicWidth" => img.size,
          "PicOffset" => i,
          "PicSpeed" => img.speed,
          "PicID" => id,
          "PicData" => img.encoded_data
        })
        raise unless res["error_code"].zero?
      end
    end

    def reset_images
      post({ "Command" => "Draw/ResetHttpGifId" })
    end

    def current_image_id
      post({ "Command" => "Draw/GetHttpGifId" })["PicId"]
    end

    ##
    # Send text to the sign.
    #
    # "text_width" is "number of pixels the text can use, wide"
    # "font" can only be 0 - 7
    # "align": 1 left, 2 middle, 3 right
    def send_text text, x:, y:, dir: 0, font: 0, text_width: 64, color: "#FFFFFF", align: 2, id: 1, scroll_speed: 20
      post({
        "Command" => "Draw/SendHttpText",
        "LcdId" => 0,
        "TextId" => id,
        "x" => x,
        "y" => y,
        "dir" => dir,
        "font" => font,
        "TextWidth" => text_width,
        "speed" => scroll_speed,
        "TextString" => text,
        "color" => color,
        "align" => align
      })
    end

    private

    def post data
      http = Net::HTTP.new(ip, 80)
      req = Net::HTTP::Post.new("/post")
      req.body = JSON.dump data
      response = http.request(req)
      JSON.parse(response.body)
    end
  end

  module Utils
    def hsv_to_rgb h, s, v
      # h: 0.0 to 1.0 (hue)
      # s: 0.0 to 1.0 (saturation)
      # v: 0.0 to 1.0 (value/brightness)

      c = v * s
      x = c * (1 - ((h * 6) % 2 - 1).abs)
      m = v - c

      r, g, b = case (h * 6).floor
      when 0 then [c, x, 0]
      when 1 then [x, c, 0]
      when 2 then [0, c, x]
      when 3 then [0, x, c]
      when 4 then [x, 0, c]
      when 5 then [c, 0, x]
      else [0, 0, 0]
      end

      [(r + m) * 255, (g + m) * 255, (b + m) * 255].map(&:round)
    end
    module_function :hsv_to_rgb

    def rainbow_color row, total_rows = 64
      # Map row to hue: 0 (red) to 0.75 (violet)
      # 0.75 = 270 degrees, stops before wrapping back to red
      hue = row.to_f / (total_rows - 1) * 0.75
      hsv_to_rgb(hue, 1.0, 1.0)
    end
    module_function :rainbow_color
  end
end

if $0 == __FILE__
  include Pixoo::Utils

  images = [7, 17, 29].map { |m|
    img = Pixoo::ImageBuffer.new 64, speed: 500
    64.times do |x|
      64.times do |y|
        if ((x | y) % m).zero?
          img.set_pixel x, y, *(rainbow_color(x))
        end
      end
    end
    img
  }

  dev = Pixoo::Client.find_all.first
  dev.send_animation images, id: dev.current_image_id
  sleep 1
  dev.send_text "Hello", x: 0, y: 0, id: 1
  dev.send_text "World", x: 0, y: 40, id: 2, font: 6
  #p dev
  #dev.set_channel 1
  #p dev.channel
  #p dev.noise :stop
end
