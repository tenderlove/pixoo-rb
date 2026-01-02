# Pixoo sign client for Ruby

This is just a client for the [Pixoo 64 sign](https://divoom.com/products/pixoo-64) written in Ruby.

## Example usage

Draw some stuff and then display it as an animated image:

```ruby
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
dev.send_animation images
sleep 1

# add some text
dev.send_text "Hello", x: 0, y: 0, id: 1
dev.send_text "World", x: 0, y: 40, id: 2, font: 6
```

Read a PNG and display it:

```ruby
img = Pixoo::ImageBuffer.from_png ARGV[0]

dev = Pixoo::Client.find_all.first
dev.send_animation [img]
```
