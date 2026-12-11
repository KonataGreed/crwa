module Crwa
  module QR
    ECC    = [-1, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28]
    BLOCKS = [-1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8]
    MAX_VERSION = 20
    FINDER_LIKE = [true, false, true, true, true, false, true, false, false, false, false]

    def self.print(data : String) : Bool
      puts render(data)
      true
    rescue
      puts data
      false
    end

    def self.render(text : String, border : Int32 = 2) : String
      grid = matrix(text)
      lines = [] of String
      y = -border
      while y < grid.size + border
        lines << render_row(grid, y, border)
        y += 2
      end
      lines.join('\n')
    end

    def self.matrix(text : String) : Array(Array(Bool))
      data = text.to_slice
      version = (1..MAX_VERSION).find { |v| 4 + (v <= 9 ? 8 : 16) + data.size * 8 <= data_words(v) * 8 }
      raise "qr: text too long (#{data.size} bytes)" unless version
      words = interleave(version, fill(version, data))
      canvas = Canvas.new(version)
      canvas.place(words)
      best = nil
      best_score = Int32::MAX
      8.times do |mask|
        grid = canvas.masked(mask)
        score = penalty(grid)
        if score < best_score
          best = grid
          best_score = score
        end
      end
      best || raise "qr: no mask"
    end

    def self.format_modules(size : Int32, mask : Int32) : Array({Int32, Int32, Bool})
      data = (1 << 3) | mask
      rem = data
      10.times { rem = (rem << 1) ^ ((rem >> 9) * 0x537) }
      bits = ((data << 10) | rem) ^ 0x5412
      list = [] of {Int32, Int32, Bool}
      6.times { |i| list << {8, i, ((bits >> i) & 1) == 1} }
      list << {8, 7, ((bits >> 6) & 1) == 1}
      list << {8, 8, ((bits >> 7) & 1) == 1}
      list << {7, 8, ((bits >> 8) & 1) == 1}
      (9..14).each { |i| list << {14 - i, 8, ((bits >> i) & 1) == 1} }
      8.times { |i| list << {size - 1 - i, 8, ((bits >> i) & 1) == 1} }
      (8..14).each { |i| list << {8, size - 15 + i, ((bits >> i) & 1) == 1} }
      list << {8, size - 8, true}
      list
    end

    def self.mask_hit?(mask : Int32, x : Int32, y : Int32) : Bool
      case mask
      when 0 then (x + y) % 2 == 0
      when 1 then y % 2 == 0
      when 2 then x % 3 == 0
      when 3 then (x + y) % 3 == 0
      when 4 then (x // 3 + y // 2) % 2 == 0
      when 5 then x * y % 2 + x * y % 3 == 0
      when 6 then (x * y % 2 + x * y % 3) % 2 == 0
      else        ((x + y) % 2 + x * y % 3) % 2 == 0
      end
    end

    private def self.render_row(grid : Array(Array(Bool)), y : Int32, border : Int32) : String
      size = grid.size
      String.build do |io|
        io << "\e[47;30m"
        (-border...(size + border)).each do |x|
          top = dark?(grid, x, y)
          bottom = dark?(grid, x, y + 1)
          io << (top ? (bottom ? '█' : '▀') : (bottom ? '▄' : ' '))
        end
        io << "\e[0m"
      end
    end

    private def self.dark?(grid : Array(Array(Bool)), x : Int32, y : Int32) : Bool
      x >= 0 && y >= 0 && x < grid.size && y < grid.size && grid[y][x]
    end

    private def self.raw_modules(version : Int32) : Int32
      result = (16 * version + 128) * version + 64
      if version >= 2
        count = version // 7 + 2
        result -= (25 * count - 10) * count - 55
        result -= 36 if version >= 7
      end
      result
    end

    private def self.data_words(version : Int32) : Int32
      raw_modules(version) // 8 - ECC[version] * BLOCKS[version]
    end

    private def self.add_bits(bits : Array(Int32), value : Int32, count : Int32)
      (count - 1).downto(0) { |i| bits << ((value >> i) & 1) }
    end

    private def self.fill(version : Int32, data : Bytes) : Array(Int32)
      capacity = data_words(version)
      bits = [] of Int32
      add_bits(bits, 4, 4)
      add_bits(bits, data.size, version <= 9 ? 8 : 16)
      data.each { |b| add_bits(bits, b.to_i32, 8) }
      add_bits(bits, 0, Math.min(4, capacity * 8 - bits.size))
      while bits.size % 8 != 0
        bits << 0
      end
      words = Array(Int32).new(bits.size // 8) do |i|
        (0...8).reduce(0) { |acc, j| (acc << 1) | bits[i * 8 + j] }
      end
      pad = 0xEC
      while words.size < capacity
        words << pad
        pad ^= 0xEC ^ 0x11
      end
      words
    end

    private def self.gmul(x : Int32, y : Int32) : Int32
      z = 0
      7.downto(0) do |i|
        z = (z << 1) ^ ((z >> 7) * 0x11D)
        z ^= ((y >> i) & 1) * x
      end
      z
    end

    private def self.divisor(degree : Int32) : Array(Int32)
      result = Array(Int32).new(degree, 0)
      result[degree - 1] = 1
      root = 1
      degree.times do
        degree.times do |j|
          result[j] = gmul(result[j], root)
          result[j] ^= result[j + 1] if j + 1 < degree
        end
        root = gmul(root, 2)
      end
      result
    end

    private def self.remainder(data : Array(Int32), divisor : Array(Int32)) : Array(Int32)
      result = Array(Int32).new(divisor.size, 0)
      data.each do |b|
        factor = b ^ result.shift
        result.push(0)
        divisor.each_with_index { |c, i| result[i] ^= gmul(c, factor) }
      end
      result
    end

    private def self.interleave(version : Int32, data : Array(Int32)) : Array(Int32)
      count = BLOCKS[version]
      ecc_len = ECC[version]
      total = raw_modules(version) // 8
      short_blocks = count - total % count
      short_len = total // count
      div = divisor(ecc_len)
      blocks = [] of Array(Int32)
      pos = 0
      count.times do |i|
        len = short_len - ecc_len + (i < short_blocks ? 0 : 1)
        chunk = data[pos, len]
        pos += len
        ecc = remainder(chunk, div)
        chunk = chunk + [0] if i < short_blocks
        blocks << (chunk + ecc)
      end
      result = [] of Int32
      blocks.last.size.times do |i|
        blocks.each_with_index do |block, j|
          result << block[i] if i != short_len - ecc_len || j >= short_blocks
        end
      end
      result
    end

    private def self.penalty(grid : Array(Array(Bool))) : Int32
      n = grid.size
      score = 0
      columns = Array.new(n) { |x| Array.new(n) { |y| grid[y][x] } }
      (grid + columns).each do |line|
        run = 1
        (1...n).each do |i|
          if line[i] == line[i - 1]
            run += 1
          else
            score += 3 + run - 5 if run >= 5
            run = 1
          end
        end
        score += 3 + run - 5 if run >= 5
        (0...(n - 10)).each do |i|
          segment = line[i, 11]
          score += 40 if segment == FINDER_LIKE || segment == FINDER_LIKE.reverse
        end
      end
      (0...(n - 1)).each do |y|
        (0...(n - 1)).each do |x|
          c = grid[y][x]
          score += 3 if c == grid[y][x + 1] && c == grid[y + 1][x] && c == grid[y + 1][x + 1]
        end
      end
      dark = grid.sum { |row| row.count(true) }
      total = n * n
      k = ((dark * 20 - total * 10).abs + total - 1) // total - 1
      score + Math.max(k, 0) * 10
    end

    class Canvas
      getter size : Int32
      @modules : Array(Array(Bool))
      @reserved : Array(Array(Bool))

      def initialize(@version : Int32)
        @size = @version * 4 + 17
        @modules = Array.new(@size) { Array.new(@size, false) }
        @reserved = Array.new(@size) { Array.new(@size, false) }
        draw_patterns
      end

      def masked(mask : Int32) : Array(Array(Bool))
        grid = @modules.map(&.dup)
        @size.times do |y|
          @size.times do |x|
            grid[y][x] = !grid[y][x] if !@reserved[y][x] && QR.mask_hit?(mask, x, y)
          end
        end
        QR.format_modules(@size, mask).each { |x, y, dark| grid[y][x] = dark }
        grid
      end

      def place(words : Array(Int32))
        i = 0
        right = @size - 1
        while right >= 1
          right = 5 if right == 6
          @size.times do |vert|
            2.times do |j|
              x = right - j
              upward = ((right + 1) & 2) == 0
              y = upward ? @size - 1 - vert : vert
              if !@reserved[y][x] && i < words.size * 8
                @modules[y][x] = ((words[i >> 3] >> (7 - (i & 7))) & 1) == 1
                i += 1
              end
            end
          end
          right -= 2
        end
      end

      private def put(x : Int32, y : Int32, dark : Bool)
        @modules[y][x] = dark
        @reserved[y][x] = true
      end

      private def draw_patterns
        @size.times do |i|
          put(6, i, i % 2 == 0)
          put(i, 6, i % 2 == 0)
        end
        [{3, 3}, {@size - 4, 3}, {3, @size - 4}].each do |cx, cy|
          (-4..4).each do |dy|
            (-4..4).each do |dx|
              dist = Math.max(dx.abs, dy.abs)
              x = cx + dx
              y = cy + dy
              put(x, y, dist != 2 && dist != 4) if x >= 0 && y >= 0 && x < @size && y < @size
            end
          end
        end
        draw_alignment
        QR.format_modules(@size, 0).each { |x, y, dark| put(x, y, dark) }
        draw_version
      end

      private def draw_alignment
        return if @version < 2
        count = @version // 7 + 2
        step = (@version * 8 + count * 3 + 5) // (count * 4 - 4) * 2
        positions = [6]
        pos = @size - 7
        while positions.size < count
          positions.insert(1, pos)
          pos -= step
        end
        count.times do |i|
          count.times do |j|
            next if (i == 0 && j == 0) || (i == 0 && j == count - 1) || (i == count - 1 && j == 0)
            (-2..2).each do |dy|
              (-2..2).each do |dx|
                put(positions[i] + dx, positions[j] + dy, Math.max(dx.abs, dy.abs) != 1)
              end
            end
          end
        end
      end

      private def draw_version
        return if @version < 7
        rem = @version
        12.times { rem = (rem << 1) ^ ((rem >> 11) * 0x1F25) }
        bits = (@version << 12) | rem
        18.times do |i|
          dark = ((bits >> i) & 1) == 1
          a = @size - 11 + i % 3
          b = i // 3
          put(a, b, dark)
          put(b, a, dark)
        end
      end
    end
  end
end
