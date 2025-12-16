# frozen_string_literal: true

# ターミナル制御
def hide_cursor = print("\e[?25l")
def show_cursor = print("\e[?25h")
def clear_screen = print("\e[2J")
def move(y, x) = print("\e[#{y};#{x}H")
def color256(n) = "\e[38;5;#{n}m"
def reset = "\e[0m"

# 定数定義
TERM_SIZE = [41, 110]
ROWS, COLS = TERM_SIZE
MAX_Y = ROWS + 1  # 42 (グリッド配列サイズ)
MAX_X = COLS + 1  # 111 (グリッド配列サイズ)

RED = 196
GREEN = 34
BROWN = 166
DARK_BROWN = 94

EVERYLEAF_LOGO = <<~'LOGO'
  .....................................................................................;::::::::::::::::::;,...
  ...................................,.,..............................................:cccccccccccccccc:,,,;;..
  ..................................;c.;c'...........................................:cccccccccccccc;,,,:cc;...
  .................................;cc.;cc,........................................'cccccccccccc:,,,;:cccc;....
  ................................:ccc.;ccc,......................................,cccccccccc;,,,:ccccccc,.....
  ...............................:cccc.;cccc;....................................;ccccccc:,,,;:ccccccccc'......
  .............................'cccccc.;ccccc:..................................;ccccc;,',;ccccccccccc:........
  ............................,ccccccc.;cccccc:'...............................:cc;,,,;:ccccccccccccc;.........
  ...........................;cccccccc.;cccccccc'............................':,,,;:cccccccccccccccc,..........
  ..........................:ccccccccc.;ccccccccc,...........................'';:::::::::::::::::::,...........
  ...',,,,,,,,,,,,,,,,,,,,,'cccccccccc.;ccccccccc:.###################.........................................
  ..';,.;:ccccccccccccccccc;.:cccccccc.;cccccccc;.###################..#.......................................
  ...'cc:,,.:ccccccccccccccc;.:ccccccc.;ccccccc,.#################..###........................................
  .....:ccc:;,.;:cccccccccccc:.;cccccc.;cccccc,.##############..######.........................................
  ......:cccccc;,.,:cccccccccc:.;ccccc.;ccccc'.############..########..........................................
  .......;cccccccc:,.,;:cccccccc.,cccc.;ccc:.##########...##########...........................................
  ........;ccccccccccc;,.,;cccccc.'ccc.;cc:.########..#############............................................
  .........,ccccccccccccc:;,.;:ccc.'cc.;c;.#####...###############.............................................
  ..........'cccccccccccccccc:,.,;c;.:.;;.###..##################..............................................
  ...........'cccccccccccccccccc:;.,'..'..#####################................................................
  .............''''''''''''''''''''.......#####################................................................
  .......................................,,,:cccccccccccccccccc,...............................................
  ...................................:.;,'c:;,.;cccccccccccccccc,..............................................
  ..................................:c.;c;.:ccc;..,:ccccccccccccc;.............................................
  ................................'ccc.;cc:.:ccccc:..,;ccccccccccc;............................................
  ...............................,cccc.;ccc:.;cccccccc;..,:cccccccc:...........................................
  ..............................,ccccc.;ccccc'.cccccccccc:..,;ccccccc..........................................
  .............................;cccccc.;cccccc'.ccccccccccccc;..;:cccc'........................................
  ............................:ccccccc.;ccccccc,.ccccccccccccccc:..,;cc,.......................................
  ...........................:cccccccc.;cccccccc,.:cccccccccccccccc:;..;'......................................
  ..........................cccccccccc.;ccccccccc;.,,,,,,,,,,,,,,,,,,,,'.......................................
  ..........................:ccccccccc.;ccccccccc,.............................................................
  ...........................;cccccccc.;cccccccc'..............................................................
  ............................,ccccccc.;cccccc:................................................................
  .............................'cccccc.;ccccc;.................................................................
  ...............................:cccc.;cccc;..................................................................
  ................................:ccc.;ccc,...................................................................
  .................................;cc.;cc'....................................................................
  ..................................,c.;c'.....................................................................
LOGO

# データ構造
# :alive = true/false
# :phase = :fall, :scatter, :build
Leaf = Struct.new(:x, :y, :velocity_x, :velocity_y, :alive, :phase, :target_x, :target_y, :color)

# ユーティリティ関数
def rng = @rng ||= Random.new

def spawn_leaf(cols)
  x = rng.rand(1...cols)
  y = 1
  velocity_x = rng.rand * 0.6 - 0.1
  velocity_y = rng.rand * 0.4 + 0.2
  Leaf.new(x.to_f, y.to_f, velocity_x, velocity_y, true, :fall, nil, nil)
end

def load_logo_mask
  lines = EVERYLEAF_LOGO.split("\n")
  width = lines.map(&:length).max
  lines.map! { |ln| ln.ljust(width, ' ') }
  grid = lines.map { |ln| ln.chars.map { |ch| ch != ' ' && ch != '.' } }
  color_grid = lines.map do |ln|
    ln.chars.map do |ch|
      case ch
      when '#' # 赤い葉の部分
        RED
      when ' ', '.'
        nil
      else
        GREEN
      end
    end
  end
  [grid, color_grid, lines.length, width]
end

def occupy!(occ, y, x) = occ[[y, x]] = true
def occupy?(occ, y, x) = occ.key?([y, x])

def top_row_fill_ratio(occ, row, min_x, max_x)
  filled = 0
  total = (min_x..max_x).count
  (min_x..max_x).each { |x| filled += 1 if occ.key?([row, x]) }
  total.zero? ? 0.0 : filled.to_f / total
end

# 描画ヘルパー
def clear_buffers!(gc, gl)
  (1...MAX_Y).each do |y|
    (1...MAX_X).each do |x|
      gc[y][x] = ' '
      gl[y][x] = nil
    end
  end
end

def draw_cell(gc, gl, y, x, ch, col)
  return if y < 1 || x < 1 || y >= MAX_Y || x >= MAX_X

  gc[y][x] = ch
  gl[y][x] = col
end

def render(gc, gl)
  move(1, 1)
  out = +''
  (1...MAX_Y).each do |y|
    line = +''
    current = nil
    (1...MAX_X).each do |x|
      col = gl[y][x]
      if col != current
        line << reset
        line << color256(col) if col
        current = col
      end
      line << gc[y][x]
    end
    line << reset
    out << line << "\n"
  end
  print out
end

# メインロジック
def falling_leaves!(
  leaves, occupied, grid_char, grid_col, cols, ground_y,
  delta_time, wind_base, wind_variation
)
  total = 0.0
  falling = true

  while falling
    total += delta_time
    clear_buffers!(grid_char, grid_col)

    # 既に積もっている葉を描画
    occupied.each_key { |(y, x)| draw_cell(grid_char, grid_col, y, x, '*', BROWN) }

    # 上部の占有率を見て「いっぱい」判定
    ratio = top_row_fill_ratio(occupied, 2, 2, cols - 2)
    falling = false if ratio >= FILL_RATIO

    # 空中の葉を更新
    leaves.each do |leaf|
      next unless leaf.alive

      gust = Math.sin(total * 3.0 + leaf.object_id % 71) * wind_variation
      leaf.velocity_x += (wind_base + gust) * 0.05
      leaf.velocity_y += 0.02 * SPEED

      leaf.velocity_x = leaf.velocity_x.clamp(-0.9, 1.25 * SPEED)
      leaf.velocity_y = leaf.velocity_y.clamp(0.10, 1.05 * SPEED)

      leaf.x += leaf.velocity_x
      leaf.y += leaf.velocity_y

      # 横端で折返し。これがないとどんどん右に寄ってく
      leaf.x = 1 if leaf.x >= (cols - 1)
      leaf.x = (cols - 2) if leaf.x < 1

      grid_x = leaf.x.round
      grid_y = leaf.y.round

      # 着地・積もり
      if grid_y >= ground_y || occupy?(occupied, grid_y + 1, grid_x)
        grid_y = [grid_y, ground_y].min
        placed = false
        [0, -1, 1, -2, 2].each do |delta_x|
          new_x = (grid_x + delta_x).clamp(1, cols - 2)
          next if occupy?(occupied, grid_y, new_x)

          occupy!(occupied, grid_y, new_x)
          leaf.alive = false
          placed = true
          break
        end
        next if placed
      end

      draw_cell(grid_char, grid_col, grid_y, grid_x, '*', (grid_y.even? ? BROWN : DARK_BROWN))
    end

    # 空中の葉を補充
    airborne_now = leaves.count(&:alive)
    need = TARGET_AIRBORNE - airborne_now
    if falling && need.positive?
      leaves.each do |leaf|
        next if leaf.alive

        new_leaf = spawn_leaf(cols)
        leaf.x = new_leaf.x
        leaf.y = new_leaf.y
        leaf.velocity_x = new_leaf.velocity_x
        leaf.velocity_y = new_leaf.velocity_y
        leaf.alive = true
        leaf.phase = :fall
        need -= 1
        break if need <= 0
      end
    end

    # 地面
    (1...cols).each { |x| draw_cell(grid_char, grid_col, ground_y, x, '_', DARK_BROWN) }

    render(grid_char, grid_col)
    sleep(delta_time)
  end
end

def show_settled!(occupied, grid_char, grid_col, cols, ground_y, duration: 0.8)
  frame_count = (duration / 0.04).to_i
  frame_count.times do
    clear_buffers!(grid_char, grid_col)
    occupied.each_key { |(y, x)| draw_cell(grid_char, grid_col, y, x, '*', BROWN) }
    (1...cols).each { |x| draw_cell(grid_char, grid_col, ground_y, x, '_', DARK_BROWN) }
    render(grid_char, grid_col)
    sleep(0.04)
  end
end

def logo_formation!(
  occupied, logo_targets, grid_char, grid_col, cols, rows,
  center_x, center_y, delta_time, scatter_time: 3.0
)
  # 積もった木の葉を画面の外へ
  mobiles = []
  occupied.each_key do |(y, x)|
    mobile = Leaf.new(x.to_f, y.to_f, 0.0, 0.0, true, :scatter, nil, nil)
    mobile.velocity_x = (0.9 + rng.rand * 0.6) * SPEED
    mobile.velocity_y = (-0.2 + rng.rand * 0.4) * SPEED
    mobiles << mobile
  end
  occupied.clear

  # ロゴ生成
  builders = []
  logo_targets.each do |(target_y, target_x, color)|
    builder = Leaf.new(center_x.to_f, center_y.to_f, 0.0, 0.0, true, :build, target_x, target_y, color)

    delta_x = target_x - builder.x
    delta_y = target_y - builder.y
    distance = Math.sqrt(delta_x * delta_x + delta_y * delta_y) + 1e-6
    builder.velocity_x = (delta_x / distance) * (0.8 + rng.rand * 0.6) * SPEED
    builder.velocity_y = (delta_y / distance) * (0.8 + rng.rand * 0.6) * SPEED
    builders << builder
  end

  t0 = Time.now
  arrived = 0

  while (Time.now - t0) < scatter_time || (arrived < builders.size)
    clear_buffers!(grid_char, grid_col)

    # 散らす側（画面外へ）
    mobiles.each do |mobile|
      next unless mobile.alive

      mobile.velocity_x += 0.06 * SPEED
      mobile.velocity_y += -0.01 * SPEED
      mobile.velocity_x *= 1.01
      mobile.velocity_y *= 1.01
      mobile.x += mobile.velocity_x
      mobile.y += mobile.velocity_y

      grid_x = mobile.x.round
      grid_y = mobile.y.round
      if grid_x.negative? || grid_x > cols || grid_y.negative? || grid_y > rows
        mobile.alive = false
        next
      end
      draw_cell(grid_char, grid_col, grid_y, grid_x, '*', BROWN)
    end

    # ロゴを作る側
    arrived = 0
    builders.each do |builder|
      next unless builder.alive

      delta_x = builder.target_x - builder.x
      delta_y = builder.target_y - builder.y
      builder.velocity_x = builder.velocity_x * 0.70 + delta_x * 0.04
      builder.velocity_y = builder.velocity_y * 0.70 + delta_y * 0.04
      builder.velocity_x *= 0.90
      builder.velocity_y *= 0.90
      builder.x += builder.velocity_x
      builder.y += builder.velocity_y

      grid_x = builder.x.round
      grid_y = builder.y.round
      if (grid_x - builder.target_x).abs <= 0 && (grid_y - builder.target_y).abs <= 0
        grid_x = builder.target_x
        grid_y = builder.target_y
        arrived += 1
      end
      draw_cell(grid_char, grid_col, grid_y, grid_x, '*', builder.color)
    end

    render(grid_char, grid_col)
    sleep(delta_time)

    break if mobiles.none?(&:alive) && arrived >= builders.size
  end
end

# 初期化
rows, cols = TERM_SIZE
ground_y = rows - 1
center_x = cols / 2
center_y = rows / 2

TARGET_AIRBORNE = 200
SPEED = 1.0
FILL_RATIO = 0.85

grid_char = Array.new(rows + 1) { Array.new(cols + 1, ' ') }
grid_col  = Array.new(rows + 1) { Array.new(cols + 1, nil) }

occupied = {}

pool_size = [TARGET_AIRBORNE * 3, 400].max
leaves = Array.new(pool_size) { spawn_leaf(cols) }
leaves.each_with_index { |leaf, index| leaf.alive = (index < TARGET_AIRBORNE) }

fps = 40.0
delta_time = 1.0 / fps
wind_base = 0.2 * SPEED # 風向き
wind_variation = 0.1 * SPEED

mask, color_mask, mh, mw = load_logo_mask
off_x = (cols - mw) / 2
off_y = (rows - mh) / 2
logo_targets = []
mh.times do |r|
  mw.times do |c|
    next unless mask[r][c]

    logo_targets << [off_y + r, off_x + c, color_mask[r][c]]
  end
end
logo_targets.shuffle!(random: rng)

# メイン実行
begin
  hide_cursor
  clear_screen

  falling_leaves!(
    leaves, occupied, grid_char, grid_col, cols, ground_y,
    delta_time, wind_base, wind_variation
  )
  show_settled!(occupied, grid_char, grid_col, cols, ground_y)
  logo_formation!(
    occupied, logo_targets, grid_char, grid_col, cols, rows,
    center_x, center_y, delta_time
  )
ensure
  show_cursor
  print reset
end

