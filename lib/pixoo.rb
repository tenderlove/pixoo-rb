require "net/http"
require "json"
require "base64"

module Pixoo
  autoload :ImageBuffer, "pixoo/image_buffer"
  autoload :JpegEncoder, "pixoo/jpeg_encoder"

  class Client
    def self.find_all
      http = Net::HTTP.new("app.divoom-gz.com", 443)
      http.use_ssl = true
      response = http.request(Net::HTTP::Post.new("/Device/ReturnSameLANDevice"))
      JSON.parse(response.body)["DeviceList"].map {
        klass = case _1["DeviceName"]
        when "Pixoo64" then Pixoo64
        when "Times Gate" then TimesGate
        else
          raise "Unknown hardware"
        end

        klass.new(_1["DevicePrivateIP"], name: _1["DeviceName"], id: _1["DeviceId"], mac: _1["DeviceMac"])
      }
    end

    attr_reader :ip

    def pixoo64?; false; end
    def times_gate?; false; end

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

    def clear_all_text
      post({ "Command" => "Draw/ClearHttpText" })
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
      post({ "Command" => "Tools/SetNoiseStatus", "NoiseStatus" => number })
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
    def send_text text, x:, y:, dir: 0, font: 0, text_width: 64, color: "#FFFFFF", align: 1, id: 1, scroll_speed: 20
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

    def new_display_item id:, type:, x:, y:, dir:, font:, width:, height:, string: nil, speed:, color:, update_time: nil, align: 1
      DisplayItem.new id, type, x, y, dir, font, width, height, string, speed, color, update_time, align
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

  class Pixoo64 < Client
    def pixoo64?; true; end

    def send_animation images, id: current_image_id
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

    def send_display_list items
      post({ "Command" => "Draw/SendHttpItemList", "ItemList" => items.map(&:to_json_hash) })
    end
  end

  class TimesGate < Client
    def times_gate?; true; end

    def send_animation images, lcd_array:, id: current_image_id
      images.each_with_index do |img, i|
        res = post({ "Command" => "Draw/SendHttpGif",
          "PicNum" => images.length,
          "PicWidth" => img.size,
          "PicOffset" => i,
          "PicSpeed" => img.speed,
          "PicID" => id,
          "LcdArray" => lcd_array,
          "PicData" => img.jpeg_encoding
        })
        raise unless res["error_code"].zero?
      end
    end

    def send_display_list items, background_gif:, lcd_index:
      #post({
      #  "Command" => "Draw/SendHttpItemList",
      #  "LcdIndex" => lcd_index,
      #  "NewFlag" => 1,
      #  "BackgroundGif" => "http://f.divoom-gz.com/64_64.gif",
      #  "ItemList" => items.map(&:to_json_hash)
      #})
      p items.map(&:to_json_hash)
      post(
        {
          "Command" => "Draw/SendHttpItemList",
          "LcdIndex" => 4,
          "NewFlag" => 1,
          "BackgroudGif" => "http://f.divoom-gz.com/64_64.gif",
          "ItemList" => items.map(&:to_json_hash)
          #[
          #  {
          #    "TextId" => 2,
          #    "type" => 22,
          #    "x" => 0,
          #    "y" => 0,
          #    "dir" => 0,
          #    "font" => 18,
          #    "TextWidth" => 64,
          #    "Textheight" => 5,
          #    "speed" => 10,
          #    "align" => 1,
          #    "TextString" => "PM2-5:",
          #    "color" => "#FFFFFF"
          #  },
          #]
        }
      )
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

  class DisplayItem
    SECOND = 1           # sceocnd , font should include digit
    MIN = 2              # min, font should include digit
    HOUR = 3             # hour, font should include digit
    TIME_AM_PM = 4      # am or pm, font should include a,m,p
    HOUR_MIN = 5         # hour：min , font should include digit
    HOUR_MIN_SEC = 6     # hour:min:sec, , font should include digit
    YEAR = 7             # year,, font should include digit
    DAY = 8              # day, font should include digit
    MON = 9              # month, font should include digit
    MON_YEAR = 10         # mon-year, font should include digit
    ENG_MONTH_DOT_DAY = 11# month, font should include english letters
    DATE_WEEK_YEAR = 12   # day:month:year, font should include digit
    ENG_WEEK = 13         # /weekday-"SU","MO","TU","WE","TH","FR","SA", font should include english letters
    ENG_WEEK_THREE = 14         # weekday-"SUN","MON","TUE","WED","THU","FRI","SAT", font should include english letters
    ENG_WEEK_ALL = 15         # weekday-"SUNDAY","MONDAY","TUESDAY","WEDNESDAY","THURSDAY","FRIDAY","SATURDAY", font should include english letters
    ENG_MON = 16         # month-"JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC", font should include english letters
    TEMP_DIGIT = 17         # temperature, font should include digit and c,f
    TODAY_MAX_TEMP = 18         # the max temperature, font should include digit and c,f
    TODAY_MIN_TEMP = 19        # the min temperature, font should include digit and c,f
    WEATHER_WORD = 20         # the weather, font should include english letters
    NOISE_DIGIT = 21          # the nosie value, font should include digit 
    TEXT_MESSAGE = 22   # the text string, font should include text information
    NET_TEXT_MESSAGE = 23   # the url request string, font should include url information, respone should be json encode including the "DispData" string element, eg:http:# appin.divoom-gz.com/Device/ReturnCurrentDate?test=0 repone {"DispData": "2022-01-22 13:51:56"}

    def initialize id, type, x, y, dir, font, width, height, string, speed, color, update_time, align
      raise ArgumentError unless id.positive?

      @id = id
      @type = type
      @x = x
      @y = y
      @dir = dir
      @font = font
      @width = width
      @height = height
      @string = string
      @speed = speed
      @color = color
      @update_time = update_time
      @align = align
    end

    def to_json_hash
      hash = {
        "TextId" => @id,
        "type" => @type,
        "x" => @x,
        "y" => @y,
        "dir" => @dir,
        "font" => @font,
        "TextWidth" => @width,
        "Textheight" => @height,
        "speed" => @speed,
        "align" => @align,
        "color" => @color
      }
      hash["TextString"] = @string if @string
      hash["update_time"] = @update_time if @update_time
      hash
    end
  end
end

if $0 == __FILE__
  p Pixoo::Client.find_all
  dev = Pixoo::Client.find_all.first

  img = Pixoo::ImageBuffer.from_png ARGV[0]
  dev.send_animation [img]
  sleep 1

  #item = dev.new_display_item(id: 1,
  #  type: Pixoo::DisplayItem::HOUR_MIN_SEC,
  #  x: 0,
  #  y: 0,
  #  dir: 0,
  #  font: 18,
  #  width: 64,
  #  height: 13,
  #  speed: 20,
  #  color: "#FFFFFF",
  #  align: 2)

  label = dev.new_display_item(id: 1,
    type: Pixoo::DisplayItem::TEXT_MESSAGE,
    x: 0,
    y: 0,
    dir: 0,
    font: 18,
    width: 64,
    height: 5,
    string: "PM2-5:",
    speed: 10,
    color: "#FF0000",
    align: 1)

  value = dev.new_display_item(id: 2,
    type: Pixoo::DisplayItem::NET_TEXT_MESSAGE,
    x: 23,
    y: 0,
    dir: 0,
    font: 18,
    width: 64,
    height: 5,
    string: "http://tender.home:9292/reading?floor=main&room=office&measurement=pm2.5",
    speed: 10,
    color: "#FFFFFF",
    update_time: 2,
    align: 1)

  label2 = dev.new_display_item(id: 3,
    type: Pixoo::DisplayItem::TEXT_MESSAGE,
    x: 0,
    y: 6,
    dir: 0,
    font: 18,
    width: 64,
    height: 5,
    string: "CO2:",
    speed: 10,
    color: "#FF0000",
    align: 1)

  co2v = dev.new_display_item(id: 4,
    type: Pixoo::DisplayItem::NET_TEXT_MESSAGE,
    x: 23,
    y: 6,
    dir: 0,
    font: 18,
    width: 64,
    height: 5,
    string: "http://tender.home:9292/reading?floor=main&room=office&measurement=co2",
    speed: 10,
    update_time: 2,
    color: "#FFFFFF",
    align: 1)


  #dev.clear_all_text
  p dev.send_display_list [label, value, label2, co2v]
end
