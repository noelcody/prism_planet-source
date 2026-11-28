pico-8 cartridge // http://www.pico-8.com
version 43
__lua__
FLAG_SOLID = 0
FLAG_CLEAR = 1
FLAG_ONE_WAY = 2
FLAG_BUMPER = 3
FLAG_CREATURE_COVER = 4
FLAG_GEMLIKE = 5
FLAG_AMBIENT = 6
GLASS_TILE = 40
RGLASS_TILE = 41
BLOCK_TILE = 42
GLASS_FLASH_T = 5
TITLE_TILE = 22
DECOR_TILE = 31
STARGATE_TILE = 52
SG_EXIT_FLOOR_ROW = 4
SG_END_X = 358
PORTAL_TILE = 23
BLUE_PORTAL_TILE = 26
GEM_BLUE_TILE = 36
GEM_RED_TILE = 37
GEM_YELLOW_TILE = 38
STATUE_TILE = 72
STATUE_ALT_TILE = 73
STATUE_ALT2_TILE = 74
STATUE_ALT3_TILE = 75
STATUE_GATE_TILE = 76
BOUNCER_TILE = 80
PRISM_BEETLE_TILE = 56
PRISM_INTEREST_T = 15
PRISM_PICKUP_PAUSE = 2
TILE_RETURN_T = 30
ROOM_CLEAR_WAVE_T = 36
WORLD_CLEAR_PORTAL_FLASH_T = 45
WORLD_CLEAR_HUD_FLASH_DURATION = 48
BUBBLE_POP_T = 15
BOUNCER_JUMP_WINDOW = 4
BOUNCER_BOOST_ENERGY = 8.5
STATUE_WAVE_STEP = 2
STATUE_WAVE_GAP = 20
GEM_SPR = 55
GEM_EMPTY_SPR = 56
BLUE_CREATURE_TILE = 11
BLUE_JAW_LEFT = 12
BLUE_JAW_RIGHT = 13
BLUE_BODY_TILE = 27
RED_CREATURE_TILE = 60
YELLOW_CREATURE_TILE = 61
HORIZONTAL_BODY_TILE = 62
PLAYER_TILE = 46
LAUNCHER_TILE = 59
SPIKE_TILE = 47
LAVA_TILE = 53
LAVA_PLATFORM_TILE = 54
HORIZONTAL_CUE_SPR = 57
VERTICAL_CUE_SPR = 58
ONE_WAY_TILE = 43
PLAYER_LAND_SPR = 59
PLAYER_WALK_SPR = 60
PLAYER_JUMP_SPR = 64
PLAYER_TUMBLE_SPR = 65
PLAYER_SPIN_SPR = 69
ROOM_INTRO = 17
ROOM_LAUNCHER_TUTORIAL = 18
ROOM_TITLE = 25
GRAVITY = 0.42
P_RUN_SPEED = 1
P_DRILL_SPEED = 1.9
P_JUMP_VELOCITY = 3.1
P_DOUBLE_JUMP_VELOCITY = 2.82
P_DOUBLE_JUMP_GRAVITY = .38
P_DOUBLE_FALL_GRAVITY = .43
P_SEAM_VELOCITY = 3.6
P_SEAM_MIN_VELOCITY = 2
COYOTE_FRAMES = 5
P_BASE_LAUNCH_SCALE = 4.56
P_LAUNCH_RADIUS = 7
P_MAX_SLAM_HEIGHT = 214
SPEND_T = 20
MUSIC_STARGATE = 0
MUSIC_STARGATE_MASK = 1
MUSIC_THEME = 1
MUSIC_THEME_MASK = 3
SFX_REVEAL = 8
SFX_BASH_CREATURE = 9
SFX_STATUE = 10
SFX_GEM = 11
SFX_DEATH = 12
SFX_PACKED = 13
SFX_CHIMES = 14
HOST_ROOM_BUFFER = 0x4300
DIG_GLASS = 1
DIG_GEM = 2
DIG_BLOCK = 3
NO_DIG = 4

function _init()
  -- disable btnp repeat
  poke(0x5f5c, 255)
  -- globals have a G_ prefix. this is important for _ENV handling later in the code.
  G_time, G_freeze, G_dark = 0, 0, 0
  G_rooms, G_actors, G_fx, G_fx_top, G_coros, G_tile_traces, G_stars = {}, {}, {}, {}, {}, {}, {}
  G_respawn_banned_cells = {}
  G_sg_lit = {}
  G_shake_frames, G_shake_intensity_x, G_shake_intensity_y = 0, 0, 0
  -- init one set of background stars for use across all screens
  for i = 1, 24 do
    local sp = .15 + rnd(.25)
    -- faster stars are brighter
    add(G_stars, {rnd(128), rnd(128), sp, i < 24 and (sp > .37 and 7 or sp > .3 and 13 or 1)})
  end
  -- actor sprite id to init function which powers dynamic sprite->actor replacement at init time.
  -- this setup is nice because it allows easy editing in the map view during development.
  local adefs = {[PLAYER_TILE] = init_player, [LAVA_TILE] = init_lava, [LAUNCHER_TILE] = init_launcher, [BLUE_CREATURE_TILE] = init_creature, [RED_CREATURE_TILE] = init_creature, [YELLOW_CREATURE_TILE] = init_creature, [PRISM_BEETLE_TILE] = init_prismatic_beetle}
  for k = SPIKE_TILE, SPIKE_TILE + 3 do
    adefs[k] = init_spike
  end
  for i = 0, 31 do
    G_rooms[i + 1] = room_base(i, i % 8 * 128, i \ 8 * 128)
  end
  for celx = 0, 127 do
    for cely = 0, 63 do
      G_room = G_rooms[celx \ 16 + cely \ 16 * 8 + 1]
      -- use the init functions above and do other cell-level setup
      scan_cell(celx, cely, adefs)
    end
  end
  Map_update()
  -- start the clock
  G_game_start_time = time()
end

function _update()
  -- global frame counter
  G_time += 1
  -- hitstop. this game uses a lot of hitstop.
  G_freeze = max(G_freeze - 1)
  cls(0)
  if G_sg and G_room.finish_time then
    -- win screen
    draw_sg_ending()
    return
  end
  -- remove actors that we've flagged for destruction on the previous frame
  for i = #G_actors, 1, -1 do
    if G_actors[i].destroy then
      deli(G_actors, i)
    end
  end
  foreach(G_actors, function(a)
    a:update()
  end)
  Map_update()
  -- room updates
  G_room.is_visited = true
  -- the endgame room referred to as "stargate" throughout
  if G_sg then
    sg_update()
    update_room_clear(G_room)
  end
  -- update rooms that are playing their "all clear" celebration cycle
  foreach(G_rooms, update_room_clear)
  if not G_sg and G_world_cleared then
    update_world_clear_celebration()
  end
  if G_room.index == ROOM_TITLE and not G_title and G_player.y - G_room.camera_y >= 35 then
    G_title = true
    set_screen_shake()
    music(MUSIC_THEME, 500, MUSIC_THEME_MASK)
  end
  -- screenshake
  do_screen_shake()
  local actors = {}
  for a in all(G_actors) do
    if a.room_index == G_room.index then
      add(actors, a)
    end
  end
  -- draw everything to the screen from back to front
  draw_stars()
  draw_map()
  if G_sg and G_sg_x and not G_room.sg_actors then
    local x, y = G_sg_x * 8, G_sg_y * 8
    -- draw outline around the stargate
    rect(x - 1, y - 1, x + 32, y + 64, G_room.stargate_outline_flash and 7 or 1)
  end
  draw_ambients()
  draw_portals()
  draw_beetles()
  for z = 0, 6 do
    if z == 1 then
      draw_creature_backs()
      if G_room.index == ROOM_INTRO then
        printc("welcome! have fun", 3, 7)
        printc("c+c: double jump", 4, 12)
        printc("hold x: drill down", 5, 12)
      elseif G_room.index == ROOM_LAUNCHER_TUTORIAL and G_player.is_launched then
        printc("launcher", 10.75, 7)
        printc("c : slam", 11.75, fx_prism_color())
        printc("x : exit", 12.75, fx_prism_color())
      end
      -- draw scheduled fx
      foreach(G_fx, draw_fx)
    end
    for actor in all(actors) do
      if actor.z == z then
        draw_actor(actor)
      end
    end
    if z == 3 and not G_sg then
      -- draw map foreground
      draw_map(0x80)
    end
  end
  if G_room.is_done then
    -- draw the colorful outline if the room is cleared
    draw_clear_outline()
    if G_sg then
      draw_sg_path()
    end
  end
  for actor in all(actors) do
    if actor.draw_gems then
      -- draw gems above creature heads
      actor:draw_gems()
    end
  end
  -- some inline room draw logic
  if G_room.index == ROOM_TITLE then
    -- the title screen sequence
    -- draw the title letter by letter in order to color each letter in a cycle
    print_prism_title("prism", 44, 40, not G_title)
    print_prism_title("planet", 40, 55, not G_title)
    if G_title and G_time % 10 == 0 then
      -- fireworks on the title screen
      fx_init_bubble_pop(G_camera_x + 34 + rnd(60), G_camera_y + 34 + rnd(38), fx_prism_color())
    end
  end
  play_coros()
  -- draw scheduled foreground fx
  foreach(G_fx_top, draw_fx)
  if not (G_sg and G_room.sg_actors) then
    if G_sg then
      printc("this room is important for", 13, 1)
      printc("the end of the game", 14, 1)
    end
    draw_hud()
  end
  -- allow a cut to dark screen. used for portals to the stargate room.
  if G_dark > 0 then
    G_dark -= 1
    cls()
  end
end

function update_room_clear(r)
  if not r.clear_wave then
    return
  end
  r.clear_wave -= 1
  -- a bunch of firework effects
  if r.clear_wave == 0 then
    r.clear_wave = nil
    if r == G_room then
      fx_init_bubble_pop(G_player.x, G_player.y, true, false)
    end
  elseif r == G_room and r.clear_wave % 6 == 0 then
    local x, y = r.camera_x + 64, r.camera_y + 64
    for angle = .25, 1, .25 do
      fx_init_bubble_pop(x + cos(angle) * 60, y + sin(angle) * 60, fx_prism_color(angle * 8), false)
    end
  end
end

function draw_stars()
  for s in all(G_stars) do
    s[1] = (s[1] - s[3]) % 128
    local x, y, c = G_camera_x + s[1], G_camera_y + s[2], s[4]
    if not c or c != 1 and G_room.is_done then
      -- completed rooms get prismatic stars
      c = fx_prism_color(s[2])
    end
    pset(x, y, c)
  end
end

function draw_creature_backs()
  -- this draws the creature body along with any tiles
  -- that we need to then draw overtop
  local did_draw
  for a in all(G_actors) do
    if a.draw_back then
      did_draw = a:draw_back() or did_draw
    end
  end
  if did_draw then
    draw_map(1 << FLAG_CREATURE_COVER)
  end
end

function draw_fx(f)
  -- wrapper so we can pass a list of functions to foreach
  f()
end

function draw_actor(actor)
  local _ENV = actor
  if is_hidden then
    return
  end
  local spr_frame = state[1]
  if actor == G_player then
    if G_freeze <= 0 then
      frame += state.anim_speed or abs(dx) * 0.25
      frame %= state.frames
    end
    spr_frame += flr(frame)
  end
  local ox = actor:draw()
  -- no_spr and is_hidden are confusingly similar but this works
  if not no_spr then
    spr(spr_frame, x - 4 + (ox or 0), y - 4, 1, 1, spr_flip_x)
  end
  reset_pal()
end

function draw_clear_outline()
  -- algorithm to draw the colorful outline around a cleared room. check each
  -- tile's top and left edges. if the adjacent tile differs in solidity (solid/not)
  -- then draw a boundary line.
  local r = G_room
  local tile_at = G_sg and sg_tile or mget
  local bx, by = r.camera_x \ 8, r.camera_y \ 8
  local reach = r.clear_wave and (ROOM_CLEAR_WAVE_T - r.clear_wave) * 8
  local above = {}
  for cy = by, by + 16 do
    local left = fget(tile_at(bx - 1, cy), FLAG_CLEAR)
    for cx = bx, bx + 16 do
      -- the current tile
      local s, x, y = fget(tile_at(cx, cy), FLAG_CLEAR), cx * 8, cy * 8
      local top = above[cx]
      if cy == by then
        -- fill in the top row to start
        top = fget(tile_at(cx, cy - 1), FLAG_CLEAR)
      end
      -- cache solidity results by row
      above[cx] = s
      local left_edge, top_edge = s != left, s != top
      -- if we found a solidity mismatch then draw a prismatic line
      if (left_edge or top_edge) and (not reach or abs(x + 4 - r.clear_x) + abs(y + 4 - r.clear_y) <= reach) then
        local c, offset = fx_prism_color(cx + cy), s and 0 or 1
        if left_edge then
          local edge_x = x - offset
          line(edge_x, y, edge_x, y + 7, c)
        end
        if top_edge then
          y -= offset
          line(x, y, x + 7, y, c)
        end
      end
      left = s
    end
  end
end

function draw_map(layer)
  local x, y = G_room.camera_x, G_room.camera_y
  if G_sg then
    pal(13, 0)
  end
  map(x \ 8, y \ 8, x, y, 16, 16, layer)
  if G_sg then
    pal(13, 13)
  end
end

function scan_cell(celx, cely, adefs)
  local key, k = mget(celx, cely), celx + cely * 128
  if is_statue(key) or key == PRISM_BEETLE_TILE then
    -- don't draw ambient beetles in rooms with a prismatic beetle or statue
    G_room.no_beetles = true
  end
  local lava = key >= LAVA_TILE and key <= LAVA_PLATFORM_TILE
  if lava or key >= SPIKE_TILE and key <= SPIKE_TILE + 3 then
    -- prevent player respawn on ground with spikes or lava directly above
    G_respawn_banned_cells[k] = true
  end
  if fget(key, FLAG_AMBIENT) then
    -- a bunch of tiles have ambient effects (sparkles etc). index those here.
    add(G_room.amb, k)
  end
  if key == BLOCK_TILE then
    -- the remaining block count per room
    G_room.blocks_left += 1
  end
  if key >= PORTAL_TILE and key <= BLUE_PORTAL_TILE then
    G_room.portals[key] = k
  end
  local actor_init = adefs[key]
  if actor_init then
    if actor_init != init_creature and not lava then
      -- typically we want to clear the static sprite and replace with a dynamic actor
      mset(celx, cely, 0)
    end
    -- create the base actor. setmetatable here allows use of _ENV with actor-level writes.
    local a = add(G_actors, setmetatable({}, _env_mt))
    local _ENV = a
    state, x, y, w, h, dx, dy, frame, z, room_index = {key, frames = 1}, cel_mid(celx), cel_mid(cely), 4, 4, 0, 0, 0, 1, G_room.index
    update, draw = noop, noop
    -- actor-specific initialization
    actor_init(a, key)
  end
end

function Map_update()
  -- handle room changes
  if not G_sg and (not G_player.is_hidden or G_creature_ride) then
    local _ENV = G_player
    local old_y = y
    -- this game takes the standard pico8 map and breaks it into two blocks
    -- stacked vertically. this handles that custom "seam" and some math around
    -- tracking y position when moving across it.
    if y >= 512 and x < 512 then
      x, y = x + 512, 8
    elseif y < 0 and x >= 512 then
      x, y = x - 512, 504
    end
    if active_slam_apex_y then
      active_slam_apex_y += y - old_y
    end
    if apex_y then
      apex_y += y - old_y
    end
    local index = x \ 128 + y \ 128 * 8
    if index != G_room.index then
      -- some gravity assist when jumping up from a lower room
      if index == G_room.index - 8 and dy < -P_SEAM_MIN_VELOCITY and not is_launched and not is_hidden then
        dy = min(dy, -P_SEAM_VELOCITY)
        jump_gravity = nil
      end
      G_room = G_rooms[index + 1]
      room_index = index
      -- gather up the player's gem trail
      park_gems(_ENV)
    end
    G_camera_x, G_camera_y = G_room.camera_x, G_room.camera_y
  end
end

function printc(str, cely, color)
  -- measure text offscreen first and then center it onscreen
  print(str, G_camera_x + 64.5 - print(str, 0, -1000) / 2, G_camera_y + cely * 8, color)
end

function room_base(index, cx, cy)
  return {index = index, camera_x = cx, camera_y = cy, amb = {}, portals = {}, blocks_left = 0}
end

function draw_ambients()
  local glint = G_sg and not G_room.stargate_flash_timer and G_time % 128
  -- scan all the tiles flagged as requiring ambient fx and play those fx
  for c in all(G_room.amb) do
    local cx, cy = c % 128, c \ 128
    -- trace indicates what color of small square marker should draw for a broken tile
    local t, px, py, clr, trace = mget(cx, cy), cx * 8, cy * 8, fx_prism_color(cx + cy), (G_room.traces or G_tile_traces)[c]
    if t >= LAVA_TILE and t <= LAVA_PLATFORM_TILE and rnd() <= .1 then
      fx_init_dust_single(8, px + 1 + rnd(6), py + 6)
    end
    if G_player.is_launched and t == BLOCK_TILE or trace == t and trace >= STATUE_TILE then
      if t == BLOCK_TILE then
        -- recolor blocks when launched
        pal(6, clr)
      else
        -- recolor statue tiles
        pal_full(fx_prism_color())
      end
      -- draw the recolor over the original tile
      spr(t, px, py)
      reset_pal()
    end
    if trace and (t == 0 or trace < 0 and fget(t) & 5 == 0) then
      reset_pal()
      -- draw traces for tiles the player has removed.
      -- trace is overloaded. if negative it's a color, if positive it's a tile value.
      rectfill(px + 3, py + 3, px + 4, py + 4, trace < 0 and -trace or (trace >= STATUE_TILE or G_room.is_done and (G_time + c) % 36 < 4) and 7 or clr)
    end
    if t == BOUNCER_TILE or fget(t, FLAG_GEMLIKE) then
      fx_spark(px + 4, py + 4, 6, .06, 7)
      if t != BOUNCER_TILE then
        fx_gem_pal(cx + cy, t)
      end
      spr(t, px, py)
    end
    if t == STARGATE_TILE then
      -- the same slow prism cycle we use in the hud,
      -- so the hud and stargate exactly match in their cycle.
      local gy, clr = cy - G_sg_y, G_time \ 4 % 5 + 8
      local lit = G_sg_lit[gy % 4 * 8 + cx - G_sg_x + (gy & 4) + 1]
      if lit or glint and glint \ 3 == 7 - gy then
        -- color the stargate tile and redraw it
        if lit then
          pal_full(G_room.stargate_flash_timer and 7 or clr)
        else
          pal(13, 0)
          pal(12, glint % 3 == 1 and 7 or 6)
        end
        spr(t, px, py)
        reset_pal()
      end
      fx_spark(px + 4, py + 4, 6, .003, rnd() < .5 and 7 or clr)
    end
  end
  reset_pal()
end

function room_break_block(r, cx, cy)
  if r.is_done then
    return
  end
  r.blocks_left -= 1
  if r.blocks_left > 0 then
    return
  end
  -- the room is clear
  r.is_done = true
  r.clear_x, r.clear_y = cel_mid(cx), cel_mid(cy)
  r.clear_wave = ROOM_CLEAR_WAVE_T
  if r == G_room then
    G_freeze = max(G_freeze, 13)
    sfx(SFX_CHIMES, -1, 0, 11)
  end
  if not G_sg and world_complete() then
    -- all rooms are clear
    start_world_clear_celebration()
  end
end

function world_complete()
  for i = 1, 32 do
    if not G_rooms[i].is_done then
      return false
    end
  end
  return true
end

function sg_enter(t)
  local i, cx, cy = G_room.index, G_room.camera_x \ 8, G_room.camera_y \ 8
  G_sg = i
  -- save the current room and load the stargate into the map
  sg_swap(i, true)
  local rm = room_base(32, G_room.camera_x, G_room.camera_y)
  rm.traces = {}
  -- build a virtual room 32 and place the player in it
  G_room, G_player.room_index, G_sg_x = rm, 32
  for celx = cx, cx + 15 do
    for cely = cy, cy + 15 do
      local tile, k = mget(celx, cely), celx + cely * 128
      if tile >= PORTAL_TILE and tile <= BLUE_PORTAL_TILE then
        rm.portals[tile] = k
      elseif tile == STARGATE_TILE or tile == BLOCK_TILE then
        add(rm.amb, k)
        if tile == BLOCK_TILE then
          rm.blocks_left += 1
        elseif not G_sg_x then
          -- detect the top left corner of the stargate
          G_sg_x, G_sg_y = celx, cely
        end
      end
    end
  end
  local k = rm.portals[t]
  if k then
    sg_land(k)
  end
  sg_unlock()
  -- save entry so any death in the sg can reset the player here
  rm.entry_x, rm.entry_y = G_player.x, G_player.y
  sg_play_drone()
end

function sg_swap(index, entering)
  -- get the memory address of the index room.
  -- 0x2000 is the base map RAM.
  local a = 0x1000 + (index ^^ 16) \ 8 * 2048 + index % 8 * 16
  local b = HOST_ROOM_BUFFER
  for r = 1, 256, 16 do
    if entering then
      -- copy the map into the save buffer
      memcpy(b, a, 16)
      -- copy the next row of SG_MAP directly into map ram
      poke(a, ord(SG_MAP, r, 16))
    else
      -- copy the save buffer back to the map
      memcpy(a, b, 16)
    end
    a += 128
    b += 16
  end
end

function sg_tile(cx, cy)
  local r = G_room
  local x, y = cx - r.camera_x \ 8, cy - r.camera_y \ 8
  if x >= 16 then
    -- build the path out into the starfield
    return y >= SG_EXIT_FLOOR_ROW and 1 or 0
  end
  if x < 0 or y < 0 or y >= 16 then
    -- the starfield is empty outside the stargate room
    return 0
  end
  return mget(cx, cy)
end

function sg_follow_exit(r)
  local p = G_player
  local end_x = r.camera_x + SG_END_X
  -- don't let the player go past the end target
  p.x = min(p.x, end_x)
  -- track how for the player has walked into the starfield
  local walk = p.x - r.camera_x - 128
  r.lead = max(r.lead, min(walk, 64))
  local target = r.camera_x + flr(max(0, walk + r.lead))
  G_camera_x = max(flr(p.x) - 127, mid(G_camera_x - 2, target, G_camera_x + 2))
  if walk < 0 then
    -- player is still in the stargate room
    return
  end
  -- player has left the room and is out in the starfield
  if r.blocks_left > 0 then
    -- if player leaves through the starfield gap early then clear out the room for them
    local bx, by = r.camera_x \ 8, r.camera_y \ 8
    for y = by, by + 15 do
      for x = bx, bx + 15 do
        if mget(x, y) == BLOCK_TILE then
          G_player:dig_cell(x, y, true, true)
        end
      end
    end
  end
  -- player has reached the win screen target
  if p.x == end_x and p.y == r.camera_y + SG_EXIT_FLOOR_ROW * 8 - 4 then
    p.dx, p.dy = 0, 0
    p:set_state(STATE_STAND, true)
    -- stop the timer once the player reaches this target
    local elapsed = time() - G_game_start_time
    local seconds, cs = elapsed % 60 \ 1, elapsed % 1 * 100 \ 1
    r.finish_time = elapsed \ 60 .. ":" .. sub(100 + seconds, 2) .. "." .. sub(100 + cs, 2)
    -- start beetle dialogue
    r.greeting_timer = 0
    set_screen_shake(0, 2, 6)
  end
end

function draw_sg_path()
  -- draw prism path into the starfield
  local r = G_room
  local bx, by = r.camera_x \ 8, r.camera_y \ 8
  local floor = by + SG_EXIT_FLOOR_ROW
  for cx = max(bx + 16, G_camera_x \ 8), (G_camera_x + 127) \ 8 do
    local x, y, c = cx * 8, floor * 8, fx_prism_color(cx + floor)
    line(x, y, x + 7, y, c)
  end
end

local sg_beats = split '60,130,240,310'

function draw_sg_ending()
  local r, p = G_room, G_player
  local center = flr(p.x) - 64
  G_camera_x = min(G_camera_x + 2, center)
  if not r.win_screen_timer then
    local pressed = btnp(4) or btnp(5)
    local t, beat = r.greeting_timer, 0
    for at in all(sg_beats) do
      if t < at then
        break
      end
      beat += 1
    end
    local next_t = sg_beats[beat + 1]
    if pressed and not next_t then
      -- all dialogue is done, start the win screen sequence
      r.win_screen_timer = 0
    else
      if next_t then
        -- x and o skip dialogue forward
        t = pressed and next_t or t + 1
        if t == next_t then
          beat += 1
          sg_question_cue(beat)
        end
        r.greeting_timer = t
      end
      do_screen_shake()
      draw_stars()
      draw_sg_path()
      -- beetles hop at the very start of dialogue
      draw_beetles(t, 4)
      spr(PLAYER_TILE, p.x - 4, p.y - 4, 1, 1, p.spr_flip_x)
      if beat >= 1 then
        printc("congratulations human.", 6, 7)
      end
      if beat >= 2 then
        printc("you have reached the highest", 7.5, 7)
        printc("level of " .. prism_text("prismaticness") .. ".", 8.5, 7)
      end
      if beat >= 3 then
        printc("would you like to be", 10, 7)
        printc(prism_text("prismatic") .. " forever?", 11, 7)
      end
      if beat == 4 then
        printc(prism_text("> yes"), 13.5, 7)
      end
      return
    end
  end
  if G_camera_x == center then
    r.win_screen_timer = min(r.win_screen_timer + 1, 259)
  end
  local dt = max(0, r.win_screen_timer - 21)
  -- burst effect by pressing up on the win screen
  local burst = dt >= 238 and btnp(2)
  if r.win_screen_timer == 1 or dt == 40 or dt == 88 then
    set_screen_shake(0, dt == 88 and 3 or 2, 6)
  elseif burst then
    set_screen_shake()
  end
  do_screen_shake()
  draw_stars()
  if dt == 0 then
    draw_sg_path()
  end
  if dt <= 5 then
    draw_beetles(r.win_screen_timer, 3)
  end
  -- lerp player into win position
  local x, y = p.x, p.y + (G_camera_y + 56 - p.y) * min(dt / 40, 1)
  local c = fx_prism_color()
  pal_full(c)
  spr(PLAYER_JUMP_SPR, x - 4, y - 4, 1, 1, p.spr_flip_x)
  reset_pal()
  if dt >= 88 then
    print_prism_title("prismatic", 28, 24)
  end
  if dt >= 156 then
    printc("thank you for playing", 9.5, 7)
  end
  if dt >= 198 then
    printc("time " .. r.finish_time, 11.5, 12)
  end
  if dt >= 238 then
    local credit = "game by noel cody"
    print(credit, G_camera_x + 30, G_camera_y + 109, 1)
    print(prism_text(credit), G_camera_x + 30, G_camera_y + 108, 7)
    draw_win_screen_secrets(x, y, burst)
  end
end

function draw_portals()
  local white = G_sg and G_room.gate_locked
  if not G_sg then
    if not G_world_cleared or G_time % WORLD_CLEAR_PORTAL_FLASH_T >= 30 then
      return
    end
    -- flash portals white on/off in the overworld when the world is complete
    white = true
  end
  if white then
    pal_full(7)
  end
  for t, k in pairs(G_room.portals) do
    local x, y = k % 128 * 8, k \ 128 * 8
    spr(t - 16, x, y - 8)
    spr(t, x, y)
  end
  reset_pal()
end

function sg_play_drone()
  -- get the music pattern currently playing
  if stat(24) != MUSIC_STARGATE then
    music(MUSIC_STARGATE, 120, MUSIC_STARGATE_MASK)
  end
end

function sg_update()
  for e = 0, 3 do
    -- sparks along screen edges in the stargate room
    local d = rnd(128)
    fx_spark(G_camera_x + (e < 2 and d or e % 2 * 127), G_camera_y + (e < 2 and e % 2 * 127 or d), 4, .25, 1)
  end
  local rm = G_room
  sg_follow_exit(rm)
  if rm.hud_flash then
    -- separate updates (timer and screenshake) from draw
    if rm.hud_flash == GLASS_FLASH_T + 1 then
      set_screen_shake(0, 1, 3)
    end
    rm.hud_flash = rm.hud_flash > 1 and rm.hud_flash - 1 or nil
    if not rm.hud_flash then
      rm.flash_room = nil
    end
  end
  if not rm.stargate_flash_timer then
    return
  end
  rm.stargate_flash_timer -= 1
  -- manage the stargate animation which plays when all tiles have broken
  if rm.stargate_flash_timer == 0 then
    rm.stargate_flash_timer = nil
    sg_burst(rm)
  elseif rm.stargate_flash_timer <= 10 then
    set_screen_shake(0, rm.stargate_flash_timer % 2 * 2 - 1)
  end
end

function sg_clear_doors(rm)
  for t, k in pairs(rm.portals) do
    -- destroy portals
    local cx, cy = k % 128, k \ 128
    mset(cx, cy, 0)
    fx_init_dust_cloud(nil, cel_mid(cx), cel_mid(cy))
    if mget(cx, cy - 1) == t - 16 then
      mset(cx, cy - 1, 0)
      fx_init_dust_cloud(nil, cel_mid(cx), cel_mid(cy - 1))
    end
  end
  rm.portals = {}
end

function sg_burst(rm)
  local bx, by = G_sg_x, G_sg_y
  for cy = by, by + 7 do
    for cx = bx, bx + 3 do
      -- destroy stargate tiles
      mset(cx, cy, 0)
      fx_tile_burst(cx, cy, false, true)
    end
  end
  -- stop music
  music(-1, 0)
  -- init launcher
  local cx, cy = bx + 2, by + 6
  mset(cx, cy, LAUNCHER_TILE)
  scan_cell(cx, cy, {[LAUNCHER_TILE] = init_launcher})
  local a = G_actors[#G_actors]
  a.x, a.y, a.dx = cx * 8, cel_mid(cy) - 8, 0
  rm.sg_actors = {a}
  sfx(SFX_STATUE)
  set_screen_shake(0, 2, 8)
end

function sg_unlock()
  local rm, bx, by = G_room, G_sg_x, G_sg_y
  if not bx then
    return
  end
  rm.gate_locked = world_complete()
  add_coro(function()
    while G_dark > 0 do
      -- wait for player to enter the sg room
      yield()
    end
    local delay = 18
    if rm.gate_locked then
      wait_frames(12)
      if G_room != rm then
        return
      end
      sg_clear_doors(rm)
      delay -= 12
    end
    -- scan the stargate and activate tiles
    for n = 0, 31 do
      -- convert to the map format
      local i = n % 4 + n \ 4 % 4 * 8 + n \ 16 * 4 + 1
      local cx, cy = bx + n % 4, by + n \ 4
      if G_rooms[i].is_done and not G_sg_lit[i] and mget(cx, cy) == STARGATE_TILE then
        wait_frames(delay - 1)
        rm.hud_flash, rm.stargate_outline_flash = GLASS_FLASH_T + 1, true
        yield()
        if G_room != rm then
          return
        end
        G_sg_lit[i] = true
        rm.flash_room = i - 1
        fx_tile_burst(cx, cy, true)
        fx_glass_flash(cx, cy, G_fx_top)
        -- setup for the next tile break
        delay = 8
      end
    end
    if delay == 8 then
      wait_frames(GLASS_FLASH_T - 1)
      rm.stargate_outline_flash = rm.gate_locked
      yield()
    end
    if G_room == rm and rm.gate_locked then
      rm.stargate_outline_flash = true
      -- start the full break sequence once all tiles are broken
      rm.stargate_flash_timer = 46
    end
  end)
end

function sg_exit(t)
  if G_room.gate_locked then
    -- don't allow exit once we enter after completing the world
    return
  end
  for room in all(G_rooms) do
    -- find the matching portal in the overworld
    local k = room.portals[t]
    if k then
      -- swap back to the overworld
      sg_swap(G_sg)
      G_sg, G_sg_x = nil
      G_room, G_player.room_index = room, room.index
      sg_land(k)
      music(MUSIC_THEME, 500, MUSIC_THEME_MASK)
      return
    end
  end
end

function sg_land(k)
  G_player.x, G_player.y = cel_mid(k % 128), cel_mid(k \ 128)
end

function sg_beetle_spot(i)
  -- place 3 beetles at fixed x offset positions -24, 10 (leave room for player), 24
  local offset = i == 2 and 10 or (i - 2) * 24
  return 0, 1, G_room.camera_x + SG_END_X + offset, G_room.camera_y + SG_EXIT_FLOOR_ROW * 8 - 3, 3
end

function sg_question_cue(beat)
  set_screen_shake()
  if beat < 4 then
    chirp_sfx()
  end
end

function draw_win_screen_secrets(x, y, burst)
  local r = G_room
  if not r.peeks then
    G_fx, r.peeks = {}, {[0] = peek_creature(YELLOW_CREATURE_TILE), peek_creature(RED_CREATURE_TILE), [3] = peek_creature(BLUE_CREATURE_TILE)}
  end
  if burst then
    fx_init_bubble_pop(x, y, true)
  end
  foreach(G_fx, draw_fx)
  for b, c in pairs(r.peeks) do
    -- creep into the screen or back out if btn is not pressed
    local d = mid(0, c.depth + (btn(b) and 1 or -2), 32)
    -- draw creatures at specific places if player is holding their button
    c.depth, c.x, c.y = d, G_camera_x + (b < 1 and d - 20 or b < 2 and 132 - d or 0), G_camera_y + (b < 2 and 44 or 132 - d)
    if d > 0 then
      c:draw()
    end
  end
  reset_pal()
end

function peek_creature(key)
  -- init secret creatures that can peek into the screen at the end
  local c = setmetatable({x = 0, y = 0, z = 4, room_index = 0, depth = 0}, _env_mt)
  init_creature(c, key)
  return c
end

local hud_pops

function start_world_clear_celebration()
  G_world_cleared = true
  G_world_clear_hud_timer = nil
  add_coro(function()
    -- start at 2 to make timing more clear within the clear sequence. this coro is added at 1.
    for i = 2, ROOM_CLEAR_WAVE_T + BUBBLE_POP_T + 10 do
      -- wait for the normal room clear animation to complete
      yield()
    end
    -- start the hud flash and clear sequence
    G_world_clear_hud_timer = WORLD_CLEAR_HUD_FLASH_DURATION + BUBBLE_POP_T
    wait_frames(WORLD_CLEAR_HUD_FLASH_DURATION + 30)
    -- play the stargate drone once hud is complete
    if not G_sg then
      sg_play_drone()
    end
  end)
end

function update_world_clear_celebration()
  if (G_world_clear_hud_timer or 0) > 0 then
    G_world_clear_hud_timer -= 1
    if G_world_clear_hud_timer == BUBBLE_POP_T then
      -- set screenshake in update. if we were to call this in the draw
      -- function below it would trigger 1 frame late.
      set_screen_shake(0, 2, 8)
    end
  end
end

function draw_world_clear_hud_fx(left, top, right, bottom, timer)
  -- flash the hud white and then play fx indicating that it's complete
  if timer > BUBBLE_POP_T then
    local phase = (timer - BUBBLE_POP_T - 1) % 8
    if phase < 4 then
      if phase == 3 then
        -- play the packed creature chirp sound when the hud flashes white
        chirp_sfx()
      end
      rectfill(left, top, right, bottom, 7)
    end
  else
    if timer == BUBBLE_POP_T then
      sfx(SFX_STATUE, 2, 0, 8)
      hud_pops = {}
      fx_init_bubble_pop(left + 6, top + 6, 7, false, nil, hud_pops)
      fx_init_bubble_pop(left + 6, top + 18, 7, false, nil, hud_pops)
    end
    foreach(hud_pops, draw_fx)
  end
end

STATE_STAND = {PLAYER_TILE, grounded = true}
STATE_WALK = {PLAYER_WALK_SPR, grounded = true, frames = 4}
STATE_JUMP = {PLAYER_JUMP_SPR}
STATE_LAND = {PLAYER_LAND_SPR, grounded = true, duration = 3}
STATE_TUMBLE = {PLAYER_TUMBLE_SPR, tumble = true, frames = 4, anim_speed = 0.4}
STATE_DRILL = {PLAYER_SPIN_SPR, drill = true, frames = 3}

function init_player(player)
  G_player = player
  local _ENV = player
  h, w, z, fall_t, portal_t = 3, 3, 2, 0, 29
  ix = 0
  timers, bash_trails, gems_x, gems_y, gem_spr, passenger = {}, {}, {}, {}, {}
  last_grounded_x, last_grounded_y = x \ 8, (y + h) \ 8

  function player:update()
    local accept_input = not (is_hidden or G_creature_ride)
    ix = accept_input and tonum(btn(➡️)) - tonum(btn(⬅️)) or 0
    local x_held = accept_input and btn(❎)
    local o_pressed = accept_input and btnp(🅾️)
    local x_pressed = accept_input and btnp(❎)
    if o_pressed and not is_launched then
      -- jump buffer
      timers.jump_buf = 7
      -- bouncer-specific jump buffer
      timers.bouncer_press = BOUNCER_JUMP_WINDOW + 2
      if timers.bouncer then
        self:boost_bouncer()
      end
    end
    if is_launched then
      update_launcher(self, o_pressed, x_pressed)
    elseif x_pressed and not timers.drill_lock then
      -- bash buffer
      timers.bash_buf = (timers.bash_cd or 0) + 2
    end
    if G_freeze > 0 then
      -- hitstop. note that this comes after basic input handling above otherwise
      -- hitstop can cause inputs to be dropped.
      return
    end
    local bash_end = timers.bashing == 1
    -- general timer countdown. this happens after hitstop, so any state-related
    -- timers that inputs above started will now also unfreeze.
    for k, v in next, timers do
      v -= 1
      timers[k] = v > 0 and v or nil
    end
    if is_hidden then
      self:park_gems()
      jump_gravity = nil
      fall_t = 0
      return
    end
    local on_foot = not is_launched
    local can_drill = on_foot and not timers.drill_lock
    if can_drill and not timers.bashing then
      -- drill start
      is_drill = x_held
    end
    if can_drill and timers.bash_buf and not timers.bash_cd and (not used_air_bash or self:is_grounded()) then
      -- bash start
      self:bash(ix)
      return
    end
    if on_foot then
      local jump_buffered = timers.jump_buf
      if timers.bashing then
      elseif bash_end then
        dx = is_drill and dx / 6.5 * 1.375 or ix * P_RUN_SPEED
        if is_drill and not jump_buffered then
          G_freeze = 2
          return
        end
      elseif timers.creature_spit then
        -- creature-specific dx manipulation. this slows the player
        -- down after being spit out by a red or yellow creature.
        dx = timers.creature_spit > 1 and dx * .94 or 0
      elseif is_drill then
        -- player has momentum while drilling
        dx = ix == 0 and dx * .82 or mid(-P_DRILL_SPEED, P_DRILL_SPEED, dx + ix * .35)
      else
        dx = ix * P_RUN_SPEED
      end
      if ix != 0 then
        spr_flip_x = ix < 0
      end
      if timers.bashing then
      elseif timers.snap_jump then
        self:jump()
      elseif jump_buffered then
        if dy > 0 and self:bouncer_below() then
        elseif is_drill and self:ground_near(4, true) then
          -- if player is drilling and presses jump close to the ground
          -- then they probably want to jump off the ground. let's help
          -- them do that by snapping to the ground and then jumping.
          dy, timers.snap_jump, timers.jump_buf = 0, 2
        elseif timers.coyote then
          self:jump()
          timers.coyote = nil
        elseif dy > 0.3 and self:ground_near(8) then
        -- if the player is falling and presses jump close to the ground,
        -- they probably want to jump off the ground instead of using
        -- their double jump. wait for them to land and then let the jump
        -- buffer start a new jump.
        elseif not state.grounded and not used_double_jump then
          -- reset air bash. player gets one air bash per jump.
          used_double_jump, used_air_bash = true
          timers.bash_cd = nil
          self:jump(P_DOUBLE_JUMP_VELOCITY)
          timers.state_flash, G_freeze = 3, 2
          fx_init_dust_cloud(nil, x, y + h, false, true)
          fx_init_dust_cloud(7, x, y)
        end
      end
      -- gravity calculation
      if timers.bashing then
      -- no gravity while bashing
      elseif timers.creature_hang then
        dy = 0
      elseif abs(dy) < 0.3 then
        -- jump apex hangtime
        dy += .05
      else
        -- increased gravity when falling down. there's also a condition here
        -- for jump_gravity override which i did for a complicated tuning reason
        -- related to double-jumping up toward a room seam.
        local gravity = dy < 0 and (jump_gravity or GRAVITY) or (jump_gravity and not is_drill and P_DOUBLE_FALL_GRAVITY or GRAVITY * (is_drill and 1.6 or 1.2))
        dy = min(dy + gravity, 2.6)
      end
      -- fall_t is used to detect when we've fallen far enough to hard-land on the ground
      fall_t = dy > 0 and fall_t + 1 or 0
    end
    hit_ground = nil
    local old_x, old_y, bash_move = x, y, timers.bashing
    if is_launched then
      -- launcher movement. the launcher has a base x/y velocity which we then modify via a
      -- speed which increases during a slam.
      local speed_scale = launcher_speed_scale(timers)
      dx, dy = launcher_vx * speed_scale, launcher_vy * speed_scale
      -- check the dx path for collision
      local wall_hit = self:axis(launch_step, true, dx)
      if not wall_hit or G_freeze <= 0 then
        launcher_vy = apply_launcher_gravity(self)
        if launcher_vy >= 0 then
          rebound_ascent_gravity = nil
        end
        -- recalculate dy and check the dy path for collision
        dy = launcher_vy * speed_scale
        self:axis(launch_step, false, dy)
        apex_y = min(apex_y, y)
      end
    else
      -- normal player movement
      local odx, did_collide_x = dx, true
      local yt = 0
      -- scan the y axis and attempt the full dx movement at each y step.
      -- we run this first because this game needs to prioritize x movement
      -- over y, for example in allowing the player to slip into a gap in
      -- a wall when falling past it.
      for i = 1, flr(abs(dy)) + 1 do
        if did_collide_x then
          -- axis runs a full sweep check across dx
          did_collide_x = self:axis(move_step, true, odx)
        end
        local ys = mid(-1, 1, dy - yt)
        yt += ys
        -- move one step in the y axis. if we collide then movement is done.
        if ys != 0 and self:move_step(false, ys, ys > 0) then
          break
        end
      end
    end
    if is_hidden then
      return
    end
    if bash_move and (x != old_x or y != old_y) then
      -- bash trail FIFO queue
      add(bash_trails, {old_x, old_y, STATE_DRILL[1] + flr(frame), spr_flip_x, G_time + 4})
      if #bash_trails > 2 then
        deli(bash_trails, 1)
      end
    end
    local bounced = self:check_bouncers(old_x, old_y)
    local sweep_actors = is_launched or bash_move
    self:collide_actors(sweep_actors and old_x, sweep_actors and old_y)
    if is_hidden then
      return
    end
    local grounded = self:is_grounded() or hit_ground
    -- we've resolved all inputs and can set player state.
    -- below is fairly straightforward state management.
    if is_launched then
      -- constant tumble animation in the launcher
      self:set_state(STATE_TUMBLE)
    elseif grounded then
      timers.bouncer = nil
      if is_drill then
        self:set_state(STATE_DRILL, true)
      elseif timers.jump_pose then
        -- special case for a jump in a single tile-high space.
        -- ground detection registers the player as grounded but we want
        -- to show a jump animation anyway.
        self:set_state(STATE_JUMP, true)
      elseif not was_grounded and dy >= 0 then
        -- land on the ground
        if self:set_state(STATE_LAND, true) then
          local hard = fall_t > 13
          play_impact(true)
          fx_init_dust_cloud(nil, x, y + 3, false, not hard)
          if hard then
            set_screen_shake()
          end
        end
      else
        self:set_state(dx != 0 and STATE_WALK or STATE_STAND)
      end
      -- keep coyote frames active on the ground
      timers.coyote = COYOTE_FRAMES
      fall_t, used_double_jump, jump_gravity, used_air_bash = 0
    elseif timers.jump_pose then
      self:set_state(STATE_JUMP, true)
    elseif is_drill then
      self:set_state(STATE_DRILL, true)
    elseif not state.tumble then
      self:set_state(fall_t > 15 and STATE_TUMBLE or STATE_JUMP)
    end
    was_grounded = grounded
    if timers.snap_jump then
      self:set_state(STATE_LAND, true)
    end
    if timers.tumble then
      self:set_state(STATE_TUMBLE, true)
    end
    if timers.jump_dust and timers.jump_dust % 3 == 2 then
      fx_init_dust_single(7, x, y + 4, true)
    end
    if is_launched then
      fx_spark(x, y, 8, 1, fx_prism_color())
      if timers.slam_burst then
        fx_slam_sparks(x, y, dx, dy)
      end
    end
    -- handle portal and stargate entry
    local pt = not is_launched and state.grounded and (btnp(⬆️) or btnp(⬇️)) and mget(x \ 8, y \ 8)
    if pt and not G_room.gate_locked and G_room.portals[pt] then
      if G_sg then
        sg_exit(pt)
        last_grounded_x, last_grounded_y = x \ 8, (y + h - 1) / 8
      else
        sg_enter(pt)
      end
      self:park_gems()
      G_dark, G_freeze = 10, 10
    end
    if #gem_spr > 0 and (G_freeze <= 0 or bounced) then
      self:update_gem_trail(grounded)
    end
  end

  function player:update_gem_trail(grounded)
    local gtile = is_drill and self:ground_near(4)
    local gem_grounded = not is_launched and (grounded or gtile)
    local px, py, ground_y = x, y, gtile and gtile.cely * 8 - 4 or y
    for i = 1, #gem_spr do
      local gx, gy = gems_x[i], gems_y[i]
      if gem_grounded then
        -- when grounded each gem has a dedicated slot on the ground
        -- behind the player that it eases into each frame. this creates
        -- a settling effect.
        gx += (x + (spr_flip_x and 1 or -1) * (i * 5 + (passenger and 3 or 0)) - gx) * .6
        gy += (ground_y - gy) * .6
        if abs(gy - ground_y) < 1 then
          -- snap to ground when close
          gy = ground_y
        end
      else
        -- when in the air each gem follows the gem in front.
        -- this creates a rope-like pattern for a long gem trail.
        -- px,py start as the player position.
        local vx, vy = gx - px, gy - py
        local d = sqrt(vx ^ 2 + vy ^ 2)
        local first_gap = (is_launched or passenger) and i == 1
        local gap = first_gap and (is_launched and P_LAUNCH_RADIUS + 4 or 10) or 7
        if first_gap and d == 0 then
          vx, vy, d = spr_flip_x and 1 or -1, 0, 1
        end
        if d > gap or first_gap then
          -- pull (or push) to exactly the target gap distance
          gx, gy = px + vx * gap / d, py + vy * gap / d
        end
      end
      -- set position and store this gem's state for use in the next iteration
      gems_x[i], gems_y[i], px, py = gx, gy, gx, gy
    end
  end

  function player:ground_near(dist, snap)
    -- check for ground and conditionally snap player down to the ground
    local t = self:is_solid_edge(false, y + h + dist, true)[1]
    if snap and t then
      y = t.cely * 8 - h - 1
    end
    return t
  end

  function player:is_grounded()
    -- detect if the player is grounded for the purpose of setting last grounded
    -- state. this is where the player recovers after death.
    if dy < 0 and not hit_ground then
      return
    end
    local t = self:is_solid_edge(false, y + h + 2, true)[1]
    if not t then
      return
    end
    local cx, cy = t.celx, t.cely
    if not G_sg and (state.grounded or state.drill) and fget(mget(cx, cy), FLAG_CLEAR) then
      local above = cx + (cy - 1) * 128
      -- make sure there's space above the tile just to be safe
      local open = fget(mget(cx, cy - 1)) & 0x25 == 0
      -- disallow banned tiles. used to never allow respawn on
      -- a tile with spikes/lava on it or which has ever had spikes.
      -- this prevents various potential softlocks.
      if open and not G_respawn_banned_cells[above] and (G_tile_traces[above] or 0) <= 0 then
        last_grounded_x, last_grounded_y = cx, cy
      end
    end
    return true
  end

  function player:spend(tx, ty, s, offset)
    -- spend a gem (feed creature) and update the gem trail
    for i = 1, #gem_spr do
      if gem_spr[i] == s then
        fx_spend(x + offset, y - h - 6, tx, ty, s)
        spend_flash = G_time + 6
        timers.spend_pause = 1
        deli(gems_x, i)
        deli(gems_y, i)
        deli(gem_spr, i)
        G_freeze = SPEND_T + 1
        return true
      end
    end
  end

  function player:park_gems()
    -- gather gem trail to the player
    for i = 1, #gem_spr do
      gems_x[i], gems_y[i] = x, y
    end
  end

  function player:die(lava)
    if is_hidden then
      return
    end
    set_prismatic_tossed(self)
    timers.bouncer, timers.bouncer_press = nil
    local blast = lava and is_launched
    if blast then
      G_freeze = 4
    elseif lava then
      fx_init_dust_cloud(8, x, y + 4)
    end
    breakout_pending, jump_gravity, used_air_bash = nil
    bash_trails, timers.jump_buf = {}
    timers.bashing, timers.bash_buf = nil
    is_hidden, w, h, is_launched = true, 3, 3
    sfx(SFX_DEATH)
    set_screen_shake()
    local respawn = function()
      if G_sg then
        x, y = G_room.entry_x, G_room.entry_y
      else
        x, y = cel_mid(last_grounded_x), last_grounded_y * 8 - (h + 3)
        local top = y - h - 1
        -- protect from respawning into a ceiling
        if self:is_solid_cell(x, top, false) then
          y = top \ 8 * 8 + 9 + h
        end
      end
      self:park_gems()
      dx, dy = 0, 0
      timers.tumble = 8
      is_hidden = nil
      G_freeze = 3
      fx_init_bubble_pop(x, y, 7, true)
    end
    if blast then
      fx_lava_death(self, respawn)
    else
      add_delayed_coro(respawn, 15)
      fx_init_bubble_pop(x, y)
    end
  end

  function player:jump(velocity)
    timers.bouncer, timers.bouncer_press = nil
    -- this double jump special-case is because of some precise physics
    -- tuning related to double-jumping near a room seam
    dy = min(dy, -(velocity or P_JUMP_VELOCITY))
    jump_gravity = velocity and P_DOUBLE_JUMP_GRAVITY
    timers.jump_buf, is_drill = nil
    timers.jump_dust, timers.jump_pose = 2, 8
    play_jump()
  end

  function player:launch()
    set_prismatic_tossed(self)
    self:set_launcher_form(dx / P_BASE_LAUNCH_SCALE, dy / P_BASE_LAUNCH_SCALE)
    bash_trails, used_double_jump = {}
    if launcher_vx != 0 then
      spr_flip_x = launcher_vx < 0
    end
    self:set_state(STATE_TUMBLE, true)
  end

  function player:breakout()
    self:set_launcher_form()
    dx, dy, fall_t = 0, -P_JUMP_VELOCITY, 0
    timers.squish = nil
    timers.drill_lock, timers.state_flash, timers.tumble = 8, 3
    timers.jump_dust, timers.jump_pose = 2, 8
    self:set_state(STATE_JUMP, true)
    fx_blast_flash(x, y, 4)
    fx_init_bubble_pop(x, y, true, false)
    set_screen_shake(0, -2, 4)
    sfx(SFX_GEM)
    self:park_gems()
  end

  function player:set_launcher_form(lx, ly)
    local launching = lx and true
    local radius = launching and P_LAUNCH_RADIUS or 3
    w, h, is_launched, is_drill = radius, radius, launching
    launcher_vx, launcher_vy = lx or 0, ly or 0
    apex_y, heat = launching and y, 0
    active_slam_apex_y, rebound_ascent_gravity, slam_height, apex_credit, ceiling_kick_spent, block_ceiling_return = nil
    breakout_pending, jump_gravity, used_air_bash = nil
    timers.bouncer, timers.bouncer_press = nil
    timers.jump_buf, timers.bashing, timers.bash_buf = nil
    timers.slam_burst, timers.ricochet = nil
  end

  function player:axis(fn, horizontal, delta)
    -- `axis` is a wrapper around a launcher or player-specific step function.
    -- combines launcher/player paths to save tokens but most of the code
    -- here is specific to launcher movement.
    local ox, oy, hit = x, y
    local tight, pre_bounce_velocity
    if is_launched then
      local lo, hi
      for o in all({0, horizontal and h - 1 or w - 1, horizontal and 1 - h or -w}) do
        -- special handling for when the launcher is in a 2 tile gap. without this
        -- the launcher bounces very fast in a small gap and can get stuck.
        local cross = (horizontal and y or x) + o
        lo = lo or self:is_solid_cell(horizontal and x - 9 or cross, horizontal and cross or y - 9, false)
        hi = hi or self:is_solid_cell(horizontal and x + 9 or cross, horizontal and cross or y + 9, not horizontal)
        if lo and hi then
          tight = true
          -- we're in a small gap, slow the launcher way down
          delta = mid(-.5, .5, delta)
          break
        end
      end
      if not active_slam_apex_y then
        -- setup for code below which handles velocity remainder after a bounce
        pre_bounce_velocity = horizontal and launcher_vx or launcher_vy
      end
    end
    while delta != 0 do
      local step = mid(-1, 1, delta)
      delta -= step
      if fn(self, horizontal, step, step > 0, tight) then
        -- we found a tile collision
        if not pre_bounce_velocity or G_freeze > 0 then
          -- player movement ends here. launcher movement ends here if we don't
          -- need to handle rebound velocity.
          return true
        end
        -- now we have a special launcher case. we need to bounce off the
        -- collided surface rather than stopping on this frame, otherwise the
        -- launcher will feel too slow. first we need a special actor check.
        -- the normal player logic might miss actors if we just look at
        -- before vs. after x/y state.
        self:collide_actors(ox, oy)
        local post_bounce_velocity = horizontal and launcher_vx or launcher_vy
        if is_hidden or G_freeze > 0 or pre_bounce_velocity * post_bounce_velocity >= 0 then
          return true
        end
        -- turn the launcher around and move the remaining amount
        delta *= max(-1, post_bounce_velocity / pre_bounce_velocity)
        pre_bounce_velocity = post_bounce_velocity
        ox, oy, hit = x, y, true
      end
      if horizontal and timers.bashing then
        -- player was able to move horizontally for this step and is bashing.
        -- allow the bash to dig out the floor below.
        self:bash_floor()
      end
    end
    return hit
  end

  function player:launch_step(horizontal, step, is_positive, tight)
    local extent = horizontal and (is_positive and w or -w) or (is_positive and h + 1 or -h)
    local cpos = (horizontal and x or y) + step + extent
    local edge = self:is_solid_edge(horizontal, cpos, is_positive)
    if #edge > 0 then
      local sp = cpos \ 8 * 8
      local broke, block_hit, solid_hit, new_bounce_height
      local direction = is_positive and 1 or -1
      for _, t in next, edge do
        -- we hit a non-empty cell, dig it out
        local r = self:dig_cell(t.celx, t.cely, true, horizontal)
        if r == NO_DIG then
          solid_hit = true
        elseif r then
          broke, block_hit = true, block_hit or r == DIG_BLOCK
        end
      end
      local has_solid = solid_hit or block_hit
      -- once the launcher hits any non-empty cell directly we then want to clear out
      -- a 3x swath of cells around that cell.
      local wx, wy = horizontal and cpos or x, horizontal and y or cpos
      local mx, my = wx \ 8, wy \ 8
      for d = -1, 1 do
        local c2x, c2y = mx + (horizontal and 0 or d), my + (horizontal and d or 0)
        self:dig_cell(c2x, c2y, has_solid, horizontal)
        if block_hit and timers.slam_burst then
          -- if we're slamming then dig even more: slams can dig out the layer under
          -- this one. so slams can dig out a 2x3 section of blocks in a single frame.
          self:dig_cell(c2x + (horizontal and direction or 0), c2y + (horizontal and 0 or direction), true, horizontal)
        end
      end
      -- special handling for holding left/right into a wall at low speed
      local slow_wall = horizontal and not broke and abs(launcher_vx) < .2
      local snap = is_positive and sp - w - 1 or sp + 8 + w
      if has_solid and slow_wall then
        -- snap to the wall and don't play sfx
        x, launcher_vx = snap, 0
        return true
      end
      if broke or has_solid then
        play_impact(not broke)
      end
      if has_solid then
        -- handle bounce off a solid block or surface
        if tight then
          snap = horizontal and x or y
        end
        if horizontal then
          -- reverse vx to bounce
          x, launcher_vx = snap, -launcher_vx
          set_screen_shake(direction, 0)
          -- if in ricochet we lose almost no speed. else clamp speed.
          launcher_vx = timers.ricochet and not block_hit and launcher_vx * .98 or mid(-1.25, 1.25, launcher_vx * 1.05)
        else
          -- reverse vy to bounce
          y, launcher_vy = snap, -launcher_vy
          set_screen_shake(0, direction)
          if is_positive then
            -- floor bounce handlers
            if block_ceiling_return then
              -- bounce higher after breaking a ceiling block. this creates rebound chains
              -- when breaking blocks above the launcher which feels fun.
              new_bounce_height = min(P_MAX_SLAM_HEIGHT, y - apex_y + 4)
              G_freeze = max(G_freeze, 1)
              rebound_ascent_gravity = .14
            end
            if not active_slam_apex_y then
              -- allow the player to keep previous apex through one bounce. see comment in update_launcher.
              apex_credit = max(slam_height or 0, y - apex_y)
            end
            timers.slam_burst = nil
            if solid_hit and active_slam_apex_y then
              -- slam down against floor. ricochet is a temporary state right after a slam which causes
              -- the launcher to bounce more wildly by reducing drag and dampening.
              timers.ricochet = 18
              -- set a new target bounce height given the current slam_height. this allows
              -- the player to bounce higher by accumulating slams or height, or both.
              -- note that we don't actually have to reach the target bounce height to
              -- get credit for it, so we can spam slam to get higher. important for game feel.
              new_bounce_height = min(P_MAX_SLAM_HEIGHT, 24 + max(slam_height, y - active_slam_apex_y) * 1.08)
              -- power up heat. heat is a modifier which lasts longer than ricochet but does a similar thing.
              -- heat lets ordinary floor rebounds keep more upward speed.
              heat = max(heat, min(3, new_bounce_height / 50))
              rebound_ascent_gravity, ceiling_kick_spent = .11 * (1 + heat / 3 * .5)
              set_screen_shake(0, 2, 4)
            elseif solid_hit then
              -- normal bounce down against the floor
              if not new_bounce_height then
                rebound_ascent_gravity = nil
                -- cool off heat
                heat = max(heat - .35)
                if not timers.ricochet then
                  launcher_vy = mid(-1.3 - heat / 4, -.6, launcher_vy * (.7 + heat * .03))
                end
              end
            else
              -- bounce or slam down against a block. set heat and spring off the block.
              heat = max(heat, 2)
              if not new_bounce_height then
                launcher_vy = -min(1.8, .8 + abs(launcher_vy) / 4)
                launcher_vx = mid(-1.25, 1.25, launcher_vx * 1.08 + ix * .16)
                rebound_ascent_gravity = .09
              end
            end
            -- save slam apex as the last slam height and clear other state
            slam_height, active_slam_apex_y, block_ceiling_return = active_slam_apex_y and solid_hit and new_bounce_height or nil
            if new_bounce_height then
              -- convert our new target bounce height to a velocity for the next frame
              local rebound_vy = rebound_velocity(new_bounce_height, rebound_ascent_gravity)
              if slam_height then
                launcher_vx, launcher_vy = launcher_vx * rebound_vy / launcher_vy, rebound_vy
              else
                -- reached after bouncing off a ceiling via block_ceiling_return. keep
                -- speed if it's already built up.
                launcher_vy = min(rebound_vy, launcher_vy * .75)
              end
            else
              launcher_vy *= .98
            end
          else
            -- upward ceiling collision
            if block_hit or not ceiling_kick_spent then
              -- increase heat for one ceiling bounce per slam. this feels fun because it
              -- causes the launcher to not lose so much speed when hitting the ceiling
              -- right after a slam. ceiling_kick_spent is reset each slam and spent below.
              heat = max(heat, block_hit and 3 or 1)
            end
            local impact_speed = abs(launcher_vy)
            if block_hit then
              launcher_vy = min(3, 2.4 + impact_speed * .4)
            elseif timers.ricochet then
              launcher_vy = impact_speed * .98
            elseif ceiling_kick_spent then
              -- dampen speed on a normal ceiling hit
              launcher_vy = impact_speed * .875
            else
              launcher_vy = min(2.2, 1 + impact_speed / 3)
            end
            ceiling_kick_spent, block_ceiling_return = true, block_hit or nil
          end
          apex_y = y
        end
        G_freeze = max(G_freeze, broke and 2 or (timers.ricochet or tight) and 0 or 1)
        timers.state_flash, squish_h, squish_off, timers.squish = 2, horizontal, direction, 3
        if not block_hit then
          fx_init_dust_cloud(7, wx, wy, horizontal, false, G_fx_top)
        end
        return true
      end
    end
    -- no collision
    if horizontal then
      x += step
    else
      y += step
    end
  end

  function player:move_step(horizontal, step, is_positive)
    local extent = horizontal and (is_positive and w - 1 or -w) or (is_positive and h + 1 or -h - 1)
    local collision_pos = (horizontal and x or y) + step + extent
    local tiles = self:is_solid_edge(horizontal, collision_pos, is_positive)
    if #tiles > 0 then
      if self:gap_nudge(horizontal, step, is_positive) then
        return
      end
      local cell_start = collision_pos \ 8 * 8
      if is_drill then
        -- resolve drill+tile collision
        local has_solid, dug = self:drill_tiles(tiles, horizontal)
        if dug then
          timers.state_flash = 2
          if horizontal then
            G_freeze = max(G_freeze, timers.bashing and 3 or 2)
            if timers.bashing then
              set_screen_shake(is_positive and 1 or -1, 0, 2)
            end
          end
        end
        if not has_solid and (timers.bashing or horizontal or not is_positive) then
          -- drill up or sideways through glass by continuing movement
          if horizontal then
            x += step
          else
            y += step
          end
          return
        end
        -- we're drilling/bashing and hit a wall
        local bashing = timers.bashing
        timers.bashing = nil
        if horizontal then
          local wall_impact = abs(dx) > 1 and not wall_debounce
          if wall_impact then
            -- if bash stop immediately, if drill bounce off
            dx = bashing and 0 or -dx * .35
            if bashing then
              timers.state_flash, G_freeze = 3, 3
              set_screen_shake(is_positive and 2 or -2, 0, 3)
              fx_blast_flash(collision_pos, y, 3, 7, 1)
            end
          end
          -- debounce wall collisions while drilling so we don't get repeated sfx
          wall_debounce = true
          -- move exactly to the wall
          x = is_positive and max(x, cell_start - w) or min(x, cell_start + 8 + w)
          if wall_impact or rnd() < .1 then
            if wall_impact and not dug then
              play_impact(true)
            end
            fx_init_dust_cloud(nil, collision_pos, y, true, true, G_fx_top)
          end
        elseif is_positive then
          -- we're drilling/bashing and hit ground
          y = cell_start - (h + 1)
          if has_solid then
            hit_ground = true
          end
          -- bounce up a bit more when drilling glass
          dy = mid(-2, dug and -2 or -1, -abs(dy) * 0.7)
          -- treat a drill bounce same as player landing on ground
          timers.coyote, used_double_jump, jump_gravity = COYOTE_FRAMES
          if has_solid and rnd() < .4 then
            fx_init_dust_cloud(nil, x, collision_pos, false, true, G_fx_top)
          end
        else
          -- drill hit a solid ceiling
          y = cell_start + 9 + h
          dy = max(dy)
        end
        return true
      end
      if not horizontal and not is_positive then
        if not self:drill_tiles(tiles) then
          -- a jump is able to drill tiles. if drill_tiles returns has_solid false then move up.
          y += step
          return
        end
      end
      if not horizontal and is_positive and state.grounded and dx != 0 and not self:is_solid_cell(dx > 0 and x or x - 1, collision_pos, true) then
        -- ledge drop. start player dropping off a ledge when their center leaves the edge.
        -- this helps the player more easily drop through 1 tile-wide gaps.
        y += step
        return true
      end
      -- at this point we know we've hit a solid surface and can stop movement
      if horizontal then
        dx = 0
        x = is_positive and cell_start - w or cell_start + 8 + w
      elseif is_positive then
        y = cell_start - (h + 1)
        dy = 0
      else
        -- don't stop dy against a ceiling. this is really important for game feel.
        y = cell_start + 9 + h
      end
      return true
    end
    -- no collision at all so we can just move
    if horizontal then
      x, wall_debounce = x + step
    else
      y += step
    end
  end

  function player:drill_tiles(tiles, horizontal, bash_floor)
    -- drill out tiles and handle gem pickup
    local has_solid, dug
    for _, t in next, tiles do
      local r = self:dig_cell(t.celx, t.cely, nil, horizontal)
      if r == DIG_GLASS then
        if not dug then
          play_impact()
        end
        dug = r
      elseif r == DIG_GEM then
        dug = dug or r
      elseif r then
        has_solid = true
      end
    end
    if is_drill and has_solid and not dug and not horizontal and not bash_floor and abs(dy) > 0.5 then
      play_impact(true)
    end
    return has_solid, dug
  end

  function player:dig_cell(cx, cy, launcher_direct, horizontal)
    local tile = G_sg and sg_tile(cx, cy) or mget(cx, cy)
    if tile == TITLE_TILE then
      if fget(tile, FLAG_SOLID) then
        if launcher_direct then
          -- if the launcher hits the title tiles then make the title non-solid from here on
          fset(tile, 0)
        else
          return NO_DIG
        end
      end
      return
    end
    local is_block = tile == BLOCK_TILE
    if fget(tile, FLAG_GEMLIKE) then
      -- gem pickup
      mset(cx, cy, 0)
      local px, py, c = cel_mid(cx), cel_mid(cy), tile == GEM_RED_TILE and 8 or tile == GEM_YELLOW_TILE and 10 or 12
      local i = #gem_spr + 1
      gems_x[i], gems_y[i], gem_spr[i] = px, py, tile
      sfx(SFX_GEM)
      set_screen_shake()
      fx_init_bubble_pop(px, py, c)
      fx_glass_flash(cx, cy)
      G_freeze = max(G_freeze, 3)
      return DIG_GEM
    elseif tile == GLASS_TILE or tile == RGLASS_TILE or is_block then
      if is_block and not launcher_direct then
        return NO_DIG
      end
      if not (is_drill and not horizontal and dy > 0) then
        -- hitstop if drilling up/sideways or if in the launcher
        G_freeze = max(G_freeze, is_launched and not is_block and 1 or 2)
      end
      mset(cx, cy, 0)
      local mx, my = cel_mid(cx), cel_mid(cy)
      if is_block then
        local r = G_sg and G_room or G_rooms[cx \ 16 + cy \ 16 * 8 + 1]
        local traces = r.traces or G_tile_traces
        traces[cx + cy * 128] = tile
        room_break_block(r, cx, cy)
        fx_init_bubble_pop(mx, my)
        if horizontal then
          fx_init_bubble_pop(mx + sgn(dx) * 3, my)
        else
          fx_init_bubble_pop(mx, my + sgn(dy) * 3)
        end
        timers.block_flash = 2
      else
        if tile == RGLASS_TILE then
          self:queue_return(cx, cy, tile)
        end
        local small = is_launched
        fx_init_dust_cloud(small and 7 or nil, mx, my, nil, small)
      end
      fx_glass_flash(cx, cy)
      if is_launched and not G_sg then
        destroy_adjacent_spikes(cx, cy)
      end
      return is_block and DIG_BLOCK or DIG_GLASS
    elseif tile != 0 then
      return NO_DIG
    end
  end

  function player:is_solid_cell(px, py, moving_down)
    local cx, cy = px \ 8, py \ 8
    local tile = G_sg and sg_tile(cx, cy) or mget(cx, cy)
    if fget(tile, FLAG_ONE_WAY) then
      return moving_down and y + h < py \ 8 * 8
    end
    return fget(tile, FLAG_SOLID)
  end

  function player:draw()
    local n = G_room.clear_wave
    if n then
      fx_draw_bubble_pop(x, y, true, n)
    end
    local c = passenger
    if c then
      local ox = spr_flip_x and 3 or -4
      local blend = c.timer / 8
      -- prismatic beetle. lerp to the player while climbing on the player's back.
      c.x, c.y = x + ox + (c.board_x - ox) * blend, y - 1 + (c.board_y + 1) * blend
      c:draw()
    end
    portal_t = not is_launched and state.grounded and not G_room.gate_locked and G_room.portals[mget(x \ 8, y \ 8)] and G_dark < 1 and (portal_t + 1) % 30 or 29
    if portal_t < 18 then
      -- blinking up arrow when in front of a portal
      print("⬆️", x - 3, y - 11, 7)
    end
    local ox, oy = 0, 0
    if not is_launched then
      for trail in all(bash_trails) do
        -- draw afterimages behind the player during a bash
        local remaining = trail[5] - G_time
        if remaining <= 0 then
          -- clear after ttl expires
          del(bash_trails, trail)
        else
          pal_full(remaining > 2 and 6 or 13, 0)
          spr(trail[3], trail[1] - 4, trail[2] - 4, 1, 1, trail[4])
        end
      end
      reset_pal()
    end
    -- handle various flash states. resolves various flags and timers set elsewhere
    -- to a rendered palette draw state.
    local flash_clr, solid_flash = 7
    -- flash white when spending gems
    spend_flash = spend_flash and spend_flash - G_time > 0 and spend_flash
    -- flash the launcher on entry
    launch_flash = launch_flash and not timers.spend_pause and is_launched and G_freeze > 0
    -- hide the player sprite if the launcher is squished in any way.
    -- otherwise the player sprite clips out of the launcher oval.
    no_spr = is_launched and (breakout_pending or timers.squish or active_slam_apex_y)
    if is_launched then
      -- draw the launcher around the player here if the player is launched.
      -- the actual launcher actor is hidden at this point.
      solid_flash = not timers.spend_pause and (breakout_pending or active_slam_apex_y or timers.state_flash and timers.state_flash % 2 == 0)
      if launch_flash then
        solid_flash = G_freeze % 2 == 0
      end
      -- the final resolved color. this is prismatic if we're in the launcher
      -- and not flashing white.
      flash_clr = (solid_flash or spend_flash) and 7 or fx_prism_color()
      local br = P_LAUNCH_RADIUS
      local rx, ry = br, br
      -- squish or stretch the launcher
      if breakout_pending then
        rx, ry = br + 2, br - 2
      elseif timers.squish then
        -- squish more if breaking a block
        local sq = timers.block_flash and 3 or 2
        rx, ry = squish_h and br - sq or br + sq, squish_h and br + sq or br - sq
        local f = squish_off * sq
        if squish_h then
          ox = f
        else
          oy = f
        end
      elseif active_slam_apex_y then
        -- stretch vertically during a slam
        rx, ry = br - 2, br + 3
      end
      ovalfill(x + ox - rx, y + oy - ry, x + ox + rx, y + oy + ry, flash_clr)
    end
    if state.drill and G_freeze <= 0 then
      -- run drill animation at a low speed even if not moving
      frame = (frame + 0.5) % 3
    end
    for i = 1, #gem_spr do
      fx_gem_pal(i * 2, gem_spr[i])
      spr(GEM_SPR, gems_x[i] - 4, gems_y[i] - 4)
    end
    reset_pal()
    -- spend_pause temporarily pauses palswap while spending gems.
    -- this is a minor visual thing where i want to show the player's
    -- normal sprite if they spend a gem while bashing.
    if not timers.spend_pause and state.drill and timers.bashing then
      -- draw the main player sprite fully in color 1 while bashing
      flash_clr, solid_flash = 1, true
    end
    if spend_flash or not timers.spend_pause and (timers.state_flash or timers.block_flash or launch_flash or solid_flash) then
      pal_full(spend_flash and 7 or flash_clr, 0)
    end
    return is_launched and not spr_flip_x and 1
  end

  function player:queue_launcher_return(a)
    -- queue respawn for a launcher actor
    add_delayed_coro(function()
      while is_launched or abs(x - a.x) < w + a.w and abs(y - a.y) < h + a.h do
        -- don't respawn while the player is launched in this launcher,
        -- and don't respawn the launcher on top of the player.
        yield()
      end
      a.is_hidden = nil
      fx_init_bubble_pop(a.x, a.y, true, true)
    end, TILE_RETURN_T)
  end

  function player:queue_return(cx, cy, tile)
    -- queue return for rglass or a bouncer
    cx, cy = cx * 8 + 4, cy * 8 + 4
    add_delayed_coro(function()
      while true do
        -- don't respawn bouncers if the launcher is active. i think this ends up looking
        -- better in the room with many bouncers.
        if G_deferrable_coro_limit > 0 and not G_sg and (tile != BOUNCER_TILE or not is_launched) then
          -- don't respawn if the player is standing on the respawn tile
          if abs(x - cx) >= w + 4 or abs(y - cy) >= h + 4 then
            mset(cx \ 8, cy \ 8, tile)
            G_deferrable_coro_limit -= 1
            fx_init_bubble_pop(cx, cy, tile == BOUNCER_TILE and 12 or 7, true)
            return
          end
        end
        yield()
      end
    end, TILE_RETURN_T)
  end

  function player:check_bouncers(old_x, old_y)
    local left, right = (min(old_x, x) - w) \ 8, (max(old_x, x) + w) \ 8
    local top, bottom = (old_y - h) \ 8, (old_y + h) \ 8
    -- similar to the x/y scan we do for actors during actor collision.
    -- bouncers are tiles rather than actors so we just duplicate here.
    if G_sg then
      return
    end
    for pass = 0, 1 do
      for cx = left, right do
        for cy = top, bottom do
          if mget(cx, cy) == BOUNCER_TILE then
            mset(cx, cy, 0)
            self:queue_return(cx, cy, BOUNCER_TILE)
            sfx(SFX_REVEAL)
            set_screen_shake()
            local px, py = cel_mid(cx), cel_mid(cy)
            fx_init_bubble_pop(px, py, 12, false)
            fx_blast_flash(px, py, 4)
            if not is_launched then
              local boost = timers.bouncer_press
              self:axis(move_step, false, cy * 8 - h - 1 - y)
              used_double_jump, used_air_bash, hit_ground = nil
              timers = {state_flash = 2, jump_dust = 4}
              self:bounce(7)
              -- set a window so we can detect a boost for a few frames
              -- after this bounce. see my note in boost_bouncer.
              timers.bouncer = BOUNCER_JUMP_WINDOW
              if boost then
                self:boost_bouncer()
              end
              G_freeze = 3
              return true
            end
          end
        end
      end
      if pass == 1 or y == old_y then
        return
      end
      left, right = (x - w) \ 8, (x + w) \ 8
      top, bottom = (min(old_y, y) - h) \ 8, (max(old_y, y) + h) \ 8
    end
  end

  function player:bounce(recovery)
    dy, is_drill, jump_gravity, timers.bouncer, timers.bashing = -P_JUMP_VELOCITY
    timers.drill_lock, timers.bash_buf = recovery or 20
    self:set_state(STATE_TUMBLE, true)
  end

  function player:bouncer_below()
    if G_sg then
      return
    end
    for cy = (y + h) \ 8, (y + h + dy * (BOUNCER_JUMP_WINDOW + 1)) \ 8 do
      -- if there's a solid between the player and the bouncer then cancel lookahead
      if #self:is_solid_edge(false, cy * 8, true) > 0 then
        return
      end
      for cx = (x - w) \ 8, (x + w - 1) \ 8 do
        if mget(cx, cy) == BOUNCER_TILE then
          return true
        end
      end
    end
  end

  function player:boost_bouncer()
    -- i found during playtesting that some players wanted to press jump at
    -- the moment of hitting the bouncer rather than bouncing and double jumping.
    -- so this allows for that. if press jump right when hitting a bouncer, this
    -- is tuned to lift the same as a double jump after bounce would.
    -- here we use height = v^2 / (2g) to add some fixed height in that case.
    dy = -sqrt(dy ^ 2 + BOUNCER_BOOST_ENERGY)
    -- use up the double jump
    used_double_jump = true
    timers.jump_buf, timers.bouncer, timers.bouncer_press = nil
    timers.state_flash = 3
    fx_init_dust_cloud(nil, x, y + h, false, true)
    fx_init_dust_cloud(7, x, y)
  end

  function player:bash(ix)
    local direction = ix != 0 and ix or (spr_flip_x and -1 or 1)
    spr_flip_x = direction < 0
    -- lose prismatic beetle
    if passenger then
      set_screen_shake(spr_flip_x and 1 or -1, 0)
    end
    set_prismatic_tossed(self)
    timers.bouncer = nil
    -- use this jump's air bash
    used_air_bash = not self:is_grounded()
    is_drill, wall_debounce = true
    self:bash_floor()
    dx, dy = direction * 6.5, 0
    fall_t, jump_gravity = 0
    timers.bash_cd, timers.bashing, timers.bash_buf = 10, 3
    timers.state_flash, G_freeze = 2, 3
    self:set_state(STATE_DRILL, true)
    sfx(SFX_BASH_CREATURE, -1, 0, 4)
    fx_init_dust_cloud(7, x, y, true, false, G_fx_top)
    fx_init_bubble_pop(x, y, 7, true)
  end

  function player:gap_nudge(horizontal, step, positive)
    -- gap assist. nudge the player into 1 tile-wide gap if they're close to fitting.
    if is_launched or not horizontal and (timers.bashing or positive or dy >= 0) then
      return
    end
    if horizontal and not timers.bashing and ix != (positive and 1 or -1) then
      -- player must be holding toward the direction we're checking
      return
    end
    for dir = -1, 1, 2 do
      local ax, ay = x + (horizontal and 0 or dir), y + (horizontal and dir or 0)
      local tx, ty = ax + (horizontal and step or 0), ay + (horizontal and 0 or step)
      -- some additional conditions to avoid glitchy behavior. only nudge player up onto a ledge
      -- if they're rising up and only nudge horizontally in the direction the player is moving.
      -- then check the player's collision at the nudged position.
      local aligned = horizontal and (dir == 1 or dy <= 0) or not horizontal and (ix == 0 or ix == dir)
      if aligned and self:gap_clear(min(x, ax), min(y, ay), max(x, ax), max(y, ay)) and self:gap_clear(tx, ty, tx, ty) then
        -- nudge is valid, move the player
        x, y, wall_debounce = tx, ty
        return true
      end
    end
  end

  function player:gap_clear(left, top, right, bottom)
    top, bottom = (top - h - 1) \ 8, (bottom + h) \ 8
    for cx = (left - w) \ 8, (right + w - 1) \ 8 do
      for cy = top, bottom do
        if self:is_solid_cell(cx * 8, cy * 8, false) then
          return false
        end
      end
    end
    return true
  end

  function player:set_state(s, force)
    -- a core state change handler. states have durations and so
    -- effectively queue up unless `force` is true.
    if state == s or not force and last_state_update_time and G_time - last_state_update_time < state.duration then
      return
    end
    -- states are associated directly with sprites and animations.
    -- set frame to 0 to start the animation for this state.
    s.frames = s.frames or 1
    state, frame = s, 0
    last_state_update_time = s.duration and G_time
    return true
  end

  function player:bash_floor()
    local tiles = self:is_solid_edge(false, -flr(-y) + h + 1, true)
    local _, dug = self:drill_tiles(tiles, false, true)
    if dug == DIG_GLASS then
      set_screen_shake(G_player.spr_flip_x and 1 or -1, 0)
    end
  end

  function player:clear_statue_tiles(cx, cy)
    if G_sg then
      return
    end
    local cells = self:statue_cells(cx, cy)
    add_coro(function()
      -- glow for a moment
      local delay = STATUE_WAVE_GAP
      for cell in all(cells) do
        for i = 1, delay do
          while G_sg do
            yield()
          end
          yield()
        end
        while G_sg do
          yield()
        end
        local cx, cy = cell[1], cell[2]
        mset(cx, cy, 0)
        fx_tile_burst(cx, cy)
        -- short delay between each tile which creates a wave
        delay = STATUE_WAVE_STEP
      end
    end)
  end

  init_player_lua(player)
end

function init_player_lua(player)
  local _ENV = player

  function player:collide_actors(old_x, old_y)
    local actors = G_actors
    if G_sg then
      actors = G_room.sg_actors
      if not actors then
        return
      end
    end
    old_x, old_y = old_x or x, old_y or y
    local sx, sy, rx, ry = (x + old_x) / 2, (y + old_y) / 2, abs(x - old_x) / 2, abs(y - old_y) / 2
    for a in all(actors) do
      if a != self and not a.is_hidden then
        local aw, ah, ay = a.w + w, a.h + h, a.y
        local ax = abs(a.x - sx)
        -- initial cheap reject if the actor is far away
        if ax < aw + rx + 1 and abs(ay - sy) < ah + ry + 1 then
          -- check horizontal/vertical collision. optionally use spans
          -- so e.g. a fast-moving launcher can't fly through an actor.
          local along_x = ax < aw + rx and abs(ay - old_y) < ah
          if along_x or abs(a.x - x) < aw and abs(ay - sy) < ah + ry then
            -- we found a collision
            if not is_launched and a.state[1] == LAUNCHER_TILE then
              -- launcher collision
              x, y = a.x, a.y
              self:launch()
              a.is_hidden = true
              self:queue_launcher_return(a)
              launch_flash, G_freeze, timers.state_flash = true, 8
              fx_init_bubble_pop(x, y, true, true)
              set_screen_shake(0, -3, 8)
              sfx(SFX_REVEAL)
              return true
            elseif a.mode then
              -- prismatic beetle collision
              a:set_boarding()
            elseif a.hazard and is_launched then
              -- launcher -> spike collision
              a:destroy_spike()
              play_impact()
            elseif a.hazard != nil then
              if not a.hazard then
                -- lava collision (hazard is a ternary)
                y = mid(old_y, is_launched and a.y or y, a.y + sgn(old_y - a.y) * (ah - (is_launched and w or 1)))
              end
              self:die(not a.hazard)
              return true
            end
          end
        end
      end
    end
  end

  function player:is_solid_edge(horizontal, pos, is_positive)
    -- check 3 points along the given edge for collision and return all collided tiles
    local tiles = {}
    for o in all(horizontal and (is_launched and {0, h - 1, 1 - h} or {0, h, -h - 1}) or {0, w - 1, -w}) do
      local wx, wy = horizontal and pos or x + o, horizontal and y + o or pos
      if self:is_solid_cell(wx, wy, not horizontal and is_positive) then
        add(tiles, {celx = wx \ 8, cely = wy \ 8})
      end
    end
    return tiles
  end

  function player:statue_cells(cx, cy)
    -- BFS for statue tiles recursively adjacent to this starting tile.
    -- use 129 to give one tile of buffer for searches off-map (with map width 128).
    local frontier, cells = {cx + cy * 129}, {}
    for cell in all(frontier) do
      local cx, cy = cell % 129, cell \ 129
      local k = cx + cy * 128
      local tile = mget(cx, cy)
      if (tile == STATUE_GATE_TILE or is_statue(tile)) and not G_tile_traces[k] then
        G_tile_traces[k] = tile
        add(cells, {cx, cy})
        for d in all({-1, 1, -129, 129}) do
          add(frontier, cell + d)
        end
      end
    end
    return cells
  end

end

function destroy_adjacent_spikes(cx, cy)
  -- destroy spikes adjacent to a tile. this is used for spikes sitting on breakable glass/blocks.
  for a in all(G_actors) do
    if a.hazard and abs(a.x \ 8 - cx) + abs(a.y \ 8 - cy) == 1 then
      a:destroy_spike()
    end
  end
end

function update_launcher(p, slam_press, exit_press)
  local _ENV = p
  if is_hidden then
    return
  end
  if breakout_pending then
    if G_freeze <= 0 then
      p:breakout()
    end
    return
  end
  if exit_press then
    breakout_pending, G_freeze = true, 3
    return
  end
  if slam_press then
    G_freeze = 0
  elseif G_freeze > 0 then
    return
  end
  local ix = ix
  -- if the launcher is already going fast don't slow it down.
  -- here we want to cap the speed that steering left/right
  -- can apply to a launcher in normal state.
  local cap = max(1.25, abs(launcher_vx))
  local brake, accel = .14, .05
  if active_slam_apex_y then
    -- less air control during a slam
    brake, accel = .075, .03
  end
  -- steering: apply left/right steering to the existing launcher speed
  launcher_vx = mid(-cap, cap, launcher_vx + ix * (ix * launcher_vx < 0 and brake or accel))
  if not active_slam_apex_y then
    -- drag: enable drag if no input or if overspeed. brake is handled above.
    if ix == 0 or ix * launcher_vx > 1.25 then
      -- apply drag. if in ricochet apply nearly no drag.
      launcher_vx *= (timers.ricochet or 0) > 1 and .997 or .97
      if abs(launcher_vx) < .015 then
        launcher_vx = 0
      end
    end
    if slam_press then
      active_slam_apex_y = apex_y
      -- carry height credit forward. allows repeated slams to get higher
      -- and higher. slam_height is the height earned from the previous
      -- bounce, so if the player presses slam anytime after reaching
      -- that height and before reaching the ground they get credit for
      -- that height as well. apex_credit helps the player by allowing an
      -- additional bounce (which i saw sometimes during playtesting).
      slam_height, apex_credit = max(slam_height or 0, apex_credit or 0), nil
      -- apply downward slam velocity
      launcher_vy = max(4.2, launcher_vy + 1.35)
      -- launcher goes faster shortly after a slam
      timers.slam_burst = 7
      -- squish briefly in the air when starting a slam
      timers.squish, squish_off, squish_h = 1, 0
      G_freeze = 3
      set_screen_shake(0, 1, 2)
      fx_init_bubble_pop(x, y, 7, false)
      sfx(SFX_REVEAL)
    end
  elseif ix == 0 then
    -- apply drag during a slam. if the player is already steering during a
    -- slam they get effectively no drag and a cleaner diagonal slam, which
    -- makes it feel more like you're aiming the slam left or right.
    launcher_vx *= .94
  end
end

function rebound_velocity(height, rebound_ascent_gravity)
  -- solve for velocity given a target height. this is similar to what we do in
  -- the bouncer code.
  return -sqrt(height / P_BASE_LAUNCH_SCALE * 2 * rebound_ascent_gravity) - rebound_ascent_gravity / 2
end

function apply_launcher_gravity(p)
  local _ENV = p
  if rebound_ascent_gravity and launcher_vy < 0 then
    -- rebound_ascent_gravity is a gravity override set on rebound which makes the
    -- launcher feel springier by bouncing up faster to the target height after a slam.
    -- so the slam rebound can move faster but still reach a reasonable target height.
    -- this ends up being important for game feel.
    return min(0, launcher_vy + rebound_ascent_gravity)
  end
  local gravity = .09
  if abs(launcher_vy) < .22 then
    -- hangtime gravity
    gravity = .04
  elseif launcher_vy >= 0 and not timers.ricochet then
    -- stronger gravity while falling unless we're in ricochet. if in ricochet
    -- we're already bouncing around quickly and can maintain normal gravity.
    gravity = .125
  end
  -- apply gravity. enforce a max speed for the fall. if we're already over
  -- max speed due to a slam, ricochet etc. then maintain that speed.
  return min(launcher_vy + gravity, max(2.7, launcher_vy))
end

function launcher_speed_scale(timers)
  -- speed everything up during a slam
  return P_BASE_LAUNCH_SCALE * (timers.slam_burst and 1.44 or 1)
end

function init_lava(a)
  local _ENV = a
  -- hazard is a ternary nil/true/false
  hazard, no_spr, w, h = false, true, 3, 3
end

function init_spike(a)
  local _ENV = a
  hazard, z, w, h = true, 0, 1.5, 1.5

  function a:destroy_spike()
    destroy = true
    fx_init_bubble_pop(x, y)
    fx_glass_flash(x \ 8, y \ 8)
  end

end

function init_launcher(a)
  local _ENV = a
  w, h, no_spr, z, dx = P_LAUNCH_RADIUS, P_LAUNCH_RADIUS, true, 0, .2
  if room_index != ROOM_LAUNCHER_TUTORIAL then
    y += 4
  end

  function a:draw()
    -- launchers drift and reverse direction when hitting a bumper
    x += dx
    local cx = (x + sgn(dx) * (w + 1)) \ 8
    -- check the full launcher height
    for cy = (y - h) \ 8, (y + h) \ 8 do
      if fget(mget(cx, cy), FLAG_BUMPER) then
        dx *= -1
        break
      end
    end
    fx_spark(x, y - 3, w + 3, .3, fx_prism_color())
    circ(x, y, w, fx_prism_color())
  end

end

function init_creature(a, key)
  local _ENV = a
  no_spr = true
  local gems_shown, gem_flash_timer, hit_flash_timer = 0, 0, 0
  local right_facing = key == YELLOW_CREATURE_TILE
  local horizontal = key != BLUE_CREATURE_TILE
  local dir = right_facing and -1 or 1
  local body_color = right_facing and 10 or horizontal and 8 or 12
  local body_tile = horizontal and HORIZONTAL_BODY_TILE or BLUE_BODY_TILE
  local gem_kind = right_facing and GEM_YELLOW_TILE or horizontal and GEM_RED_TILE or GEM_BLUE_TILE

  local function point(u, v)
    -- convert a local point in blue creature orientation to screen point position
    -- for any creature. handles rotate/translate for the red/yellow creatures.
    if horizontal then
      return x + (right_facing and 15 or 0) + v * dir, y + u
    end
    return x + u, y + v
  end

  local function box(u, v, r, b, c)
    -- convert a local rect in blue creature orientation to screen position for any creature
    local px, py = point(u, v)
    local qx, qy = point(r, b)
    rectfill(px, py, qx, qy, c)
  end

  local function picture(n, u, w)
    -- draw sprites from the spritesheet for any creature. rotate/flip the blue creature's
    -- sprites pixel by pixel to draw the red/yellow creature. translate to screen location via point().
    if horizontal then
      local sx, sy = n % 16 * 8, n \ 16 * 8
      for cu = 0, w * 8 - 1 do
        for cv = 0, 15 do
          local c = sget(sx + cu, sy + cv)
          if c > 0 then
            local px, py = point(u + cu, cv - 4)
            pset(px, py, c)
          end
        end
      end
    else
      -- blue creature can be drawn directly from the spritesheet
      spr(n, x + u, y - 4, w, 2)
    end
  end

  local function move(d)
    if horizontal then
      x += d * dir
    else
      y += d
    end
  end

  local mouth_x, mouth_y = point(16, 8)
  local fed_at, departure_timer, eating, sliding, mouth_open
  local gem_seen_timer = 0
  local home = room_index
  local body_room = home + (horizontal and dir or 8)
  if not horizontal and body_room >= 32 then
    -- handle the vertical map layout
    body_room = (home + 4) % 8
  end
  local party_timer = home == ROOM_TITLE and 0 or 120

  local function clear_head(inset)
    -- clear a set of backing map tiles on the creature's head
    for cx = inset, 3 - inset do
      for cy = 0, 2 - inset do
        local px, py = point(cx * 8 - 4, cy * 8 - 4)
        mset(px \ 8, py \ 8, 0)
      end
    end
  end

  local function draw_body()
    box(-4, 18, 27, max(18, horizontal and (right_facing and x + 15 - G_camera_x or G_camera_x + 127 - x) or G_camera_y + 127 - y), flashing and 7 or body_color)
  end

  function a:draw_back()
    -- first draw pass. draw the creature's body in the background behind the map.
    if not fed_at then
      flashing = hit_flash_timer > 0
    end
    if z == 4 then
      return
    end
    if room_index == G_room.index then
      draw_body()
    elseif G_room.index == body_room then
      local bx, by = G_camera_x + x % 128 - 4, G_camera_y + y % 128 - 4
      rectfill(horizontal and G_camera_x or bx, horizontal and by or G_camera_y, horizontal and G_camera_x + 127 or bx + 31, horizontal and by + 31 or G_camera_y + 127, body_color)
    else
      return
    end
    return true
  end

  function a:draw()
    pal(12, body_color)
    if horizontal and not sliding and not departure_timer then
      -- rect to hide backing map tiles behind the head
      box(-4, -4, 27, 19, 0)
    end
    if flashing then
      pal_full(7)
    end
    if z == 4 then
      -- pull the creature to the foreground when eating the player
      draw_body()
    end
    box(-4, 12, 27, 19, body_color)
    -- "party" is the chomps that the first blue creature does on the title screen
    local party = G_title and party_timer < 120
    local party_open = party and party_timer % 40 < 20 and not eating
    if mouth_open or fed_at or gem_seen_timer >= 15 or party_open then
      -- open jaws
      box(1, -4, 21, 11, 0)
      picture(BLUE_JAW_LEFT, -4, 1)
      picture(BLUE_JAW_RIGHT, 20, 1)
    else
      picture(BLUE_CREATURE_TILE, -4, 4)
    end
    if party then
      party_timer += 1
    end
    -- draw the eye. creatures blink periodically. this is a detail that adds
    -- life to the world even if the player isn't totally aware of it.
    local blink = G_time % 150 < 10
    if blink then
      box(5, 16, 6, 17, body_color)
    end
    box(blink and 6 or 5, blink and 15 or 16, 6, 17, 0)
    pal()
  end

  function a:draw_gems()
    local waiting = gems_shown == 0 and not eating and gem_seen_timer >= 15
    if gems_shown == 0 and not waiting then
      return
    end
    if gem_flash_timer > 0 then
      gem_flash_timer -= 1
      pal_full(7)
    end
    if fed_at then
      local ax, ay = point(8, -16)
      if flashing then
        -- once fully fed draw an arrow sprite pointing at the mouth
        spr(horizontal and HORIZONTAL_CUE_SPR or VERTICAL_CUE_SPR, ax - (right_facing and 7 or 0), ay, 1, 1, right_facing)
      end
    else
      if gem_flash_timer <= 0 then
        fx_gem_pal(0, gem_kind)
        if horizontal then
          pal(15, right_facing and 9 or 2)
        end
      end
      for i = 1, 3 do
        -- draw gem icons and empty slots above the creature's head
        spr((i <= gems_shown or waiting and G_time % 30 < 18) and GEM_SPR or GEM_EMPTY_SPR, x + i * 8 - 8, y - (horizontal and 15 or 17))
      end
    end
    reset_pal()
  end

  function a:update()
    local p = G_player
    hit_flash_timer = max(hit_flash_timer - 1)
    if fed_at then
      -- flash and make sound if fully fed
      local cycle_frame = (G_time - fed_at) % 90
      flashing = cycle_frame % 30 < 18
      if cycle_frame == 0 and room_index == G_room.index then
        chirp_sfx()
      end
    end
    if departure_timer then
      -- animations run after eating the player and sliding to the next screen
      departure_timer -= 1
      if departure_timer == 35 then
        mouth_open = true
        -- spit out the player
        p.dx, p.dy, p.is_hidden = horizontal and -5.9 * dir or 0, horizontal and 0 or -5.9
        G_creature_ride = nil
        p.timers.tumble, p.timers.jump_dust = 20, 12
        if horizontal then
          -- animation timers
          p.timers.creature_spit, p.timers.creature_hang, p.timers.drill_lock = 11, 12, 12
        end
        p:park_gems()
        fx_init_bubble_pop(p.x, p.y + 4, 7, false)
        sfx(SFX_BASH_CREATURE, -1, 8, 12)
        set_screen_shake(0, 2)
      elseif departure_timer == 19 then
        -- close mouth
        mouth_open = nil
        set_screen_shake(0, 2)
      elseif departure_timer == 14 then
        -- pause before leaving
        G_freeze = 12
        p.z = 2
      end
      if departure_timer == 7 then
        set_screen_shake(0, 3)
      end
      -- the creature exit animation encoded as ord values. each value
      -- moves the creature by a specific pixel amount. i tried doing this
      -- with lerps first but ultimately this resulted in a better animation.
      -- 0 stands still, / backs up, other values move more quickly.
      move(ord("0pP@8420000000////000000000000000000000000", departure_timer) - 48)
      if departure_timer < 3 then
        destroy = true
      end
      return
    end
    if sliding then
      -- slide down from initial position to where we start the spit-out and exit
      move(1.5)
      if not horizontal and y + 4 >= 512 then
        -- handle vertical screen wrap
        x, y = (x + 512) % 1024, 4
      end
      p.x, p.y = point(12, 4)
      room_index = p.x \ 128 + p.y \ 128 * 8
      if room_index != home then
        local depth = horizontal and x - room_index % 8 * 128 or y - room_index \ 8 * 128
        if (right_facing and 112 - depth or depth) > 44 then
          -- trigger all the animation above
          departure_timer, sliding = 43
        end
      end
      return
    end
    if eating or room_index != G_room.index then
      gem_seen_timer = 0
      return
    end
    -- diff player gems against open creature gem slots
    local gems_to_feed = min(3 - gems_shown, count(p.gem_spr, gem_kind))
    if gems_to_feed > 0 then
      -- player has entered the screen and has gems that the creature wants.
      -- open mouth and flash twice with a sound. then flash and make sound on a loop.
      gem_seen_timer += 1
      if gem_seen_timer == 106 then
        gem_seen_timer = 16
      end
      if gem_seen_timer == 15 or gem_seen_timer == 105 or gem_seen_timer == 21 then
        hit_flash_timer = gem_seen_timer == 15 and 4 or 3
        chirp_sfx()
        if gem_seen_timer == 15 then
          fx_init_bubble_pop(mouth_x, mouth_y, 7, false)
          fx_init_dust_cloud(nil, mouth_x, mouth_y, horizontal, nil, G_fx_top)
          set_screen_shake()
        end
      end
    else
      gem_seen_timer = 0
    end
    -- set up the hitbox for player feeding gems
    local pu, pv = p.x - x, p.y - y
    if horizontal then
      pu, pv = pv, right_facing and 15 - pu or pu
    end
    if gems_to_feed > 0 and (horizontal and abs(pu - 12) < 16 and abs(pv + 12) < 16 or not horizontal and abs(pu - 16) < 25 and abs(pv - 8) < 32) then
      for i = 1, gems_to_feed do
        -- feed gems! pass an offset so we get a spread visually for multiple gems.
        p:spend(mouth_x, mouth_y, gem_kind, (i - (gems_to_feed + 1) / 2) * 6)
      end
      eating, mouth_open = true, true
      add_delayed_coro(function()
        -- close jaws and eat gems. this uses the same SPEND_T as the p:spend above
        -- so will fire once gems get to the creature.
        add_coro(function()
          sfx(SFX_BASH_CREATURE, -1, 8, 12)
          fx_init_bubble_pop(mouth_x, mouth_y, body_color, true)
        end)
        for i = gems_shown + 1, gems_shown + gems_to_feed do
          fx_init_bubble_pop(x + i * 8 - 4, y - (horizontal and 11 or 13), body_color)
        end
        gems_shown += gems_to_feed
        hit_flash_timer, mouth_open, eating = 5
        set_screen_shake(G_player.spr_flip_x and 1 or -1, 0)
        if gems_shown >= 3 then
          eating, hit_flash_timer, gem_flash_timer = true, 4, 3
          for delay = 6, 12, 6 do
            -- 3 flashes and open mouth after a delay once fully fed
            add_delayed_coro(function()
              hit_flash_timer, gem_flash_timer = 4, 3
              chirp_sfx()
            end, delay)
          end
          add_delayed_coro(function()
            clear_head(1)
            fed_at, eating = G_time
            set_screen_shake()
          end, 18)
        end
      end, SPEND_T)
    end
    -- detect player jumping into jaws after fully fed
    if fed_at and abs(pu - 12) < 8 and pv > 1 and (not horizontal or pv < 20) then
      eating, mouth_open, fed_at, gems_shown, z = true, true, nil, 0, 4
      G_creature_ride, p.z = true, 6
      p.dx, p.dy, p.w, p.h, p.is_launched, p.breakout_pending = 0, 0, 3, 3
      -- wait a moment and then close jaws and start the slide down
      G_freeze = 4
      add_delayed_coro(function()
        hit_flash_timer, mouth_open = 5
        set_prismatic_tossed(p)
        p.is_hidden = true
        add_coro(function()
          sfx(SFX_BASH_CREATURE, -1, 8, 12)
        end)
        local cx, cy = point(12, 8)
        fx_init_dust_cloud(nil, cx, cy)
        set_screen_shake(G_player.spr_flip_x and 3 or -3, 0, 4)
        G_freeze = 6
        add_delayed_coro(function()
          -- setup to slide down. clear the static head's solid collision tiles
          -- and init trace squares behind the creature.
          creature_trace(a, home, body_room, horizontal, right_facing, body_color, body_tile)
          clear_head(0)
          G_freeze = 35
          set_screen_shake()
          sliding = true
        end, 10)
      end, 3)
    end
    if not horizontal and not eating and p.is_drill and p.hit_ground and p.y + p.h + 1 == y - 4 and p.x + p.w - 1 >= x - 4 and p.x - p.w < x + 28 then
      hit_flash_timer = 3
      chirp_sfx()
      -- bounce off a blue creature if the player tries to drill them.
      -- design-wise this is important for right at the start of the
      -- game where the player is figuring out how to play.
      p:bounce()
    end
  end

end

function creature_trace(a, home, body_room, horizontal, right_facing, color, body_tile)
  -- draw trace squares behind the creature's head and body
  local u = (horizontal and a.y or a.x) % 128 \ 8
  local head = (horizontal and a.x or a.y) % 128 \ 8 + (right_facing and 2 or 0)
  for index in all({home, body_room}) do
    local r = G_rooms[index + 1]
    for v = index == home and not right_facing and head or 0, index == home and right_facing and head or 15 do
      for cross = u, min(u + 3, 15) do
        -- form a cross running the length of the creature x width.
        -- walk this cross section and fill it with traces.
        local cx = index % 8 * 16 + (horizontal and v or cross)
        local cy = index \ 8 * 16 + (horizontal and cross or v)
        local cell = cx + cy * 128
        if not G_tile_traces[cell] then
          -- G_tile_traces is overloaded with other trace values. a negative
          -- number in this map is parsed by the draw cycle as a color.
          G_tile_traces[cell] = -color
          if count(r.amb, cell) == 0 then
            add(r.amb, cell)
          end
        end
        if mget(cx, cy) == body_tile then
          -- clear any solid body tiles from the cross section
          mset(cx, cy, 0)
        end
      end
    end
  end
end

local beetle_colors = split '8,12,10'

-- beetles are placed randomly in rooms and walk randomly back and forth.
-- they also watch the player and run away if the player gets too close.
function init_beetle(b)
  local _ENV = b
  dir, speed, wait = rnd() < .5 and -1 or 1, .18 + rnd(.18), 0
  blink_offset = flr(rnd(110))
  return b
end

local sg_hop_lifts = split '-1,-1,-1,-1,1,2,3,3,3,3,2,1,-1,-1,-1'

function draw_beetles(hop_t, stagger)
  local r = G_room
  if r.no_beetles then
    return
  end
  if not r.beetles then
    -- lazy init
    r.beetles = {}
    local count = rnd() < .1 and 3 or 1 + flr(rnd(2))
    -- randomly look for spawn locations
    for i = 1, 512 do
      local a = flr(rnd(4)) / 4
      -- randomly orient the beetle. nx,ny point to the beetle's feet.
      local nx, ny = cos(a), sin(a)
      local x, y = G_camera_x + flr(rnd(16)) * 8 + 3.5 - nx * 6.5, G_camera_y + flr(rnd(16)) * 8 + 3.5 - ny * 6.5
      if G_sg then
        -- this is a hack to place exactly 3 beetles successfully at the end of the game with feet facing down
        nx, ny, x, y, count = sg_beetle_spot(i)
      end
      local b = init_beetle(setmetatable({x = x, y = y, nx = nx, ny = ny, color = beetle_colors[(#r.beetles + r.index) % 3 + 1]}, _env_mt))
      b.home_x = G_sg and x
      if beetle_space(b, x, y) then
        add(r.beetles, b)
        if #r.beetles == count then
          break
        end
      end
    end
  end
  for i, b in ipairs(r.beetles) do
    -- hop on the win screen
    local lift, hide_feet
    if hop_t then
      -- stagger causes beetles to offset this animation by a few frames
      local frame = hop_t - (i - 1) * stagger
      lift = sg_hop_lifts[frame] or 0
      hide_feet = lift != 0 and (frame < 5 or frame > 6)
    else
      update_beetle(b)
    end
    draw_beetle(b, b.alert, b.nx, b.ny, lift, hide_feet)
  end
end

function update_beetle(b)
  local _ENV = b
  local p = G_player
  -- `not mode` keeps prismatic beetles from running from the player
  local near_player = not mode and not G_sg and not p.is_hidden and max(abs(p.x - x), abs(p.y - y)) < 28
  if near_player then
    if not alert then
      wait = 0
    end
    -- take the negative dot product between the beetle's walking
    -- vector and the beetle/player vector. this is the direction
    -- that the beetle should run away.
    dir = sgn(ny * (p.x - x) - nx * (p.y - y))
  end
  alert = near_player
  -- move faster if the player is close
  local pace = speed * (near_player and 2 + min(2, abs(p.dx) + abs(p.dy)) or 1)
  if wait > 0 then
    wait -= 1
  else
    local next_x, next_y = x - ny * dir * pace, y + nx * dir * pace
    if beetle_space(b, next_x, next_y) then
      x, y = next_x, next_y
    else
      -- beetle can't walk further, turn around and wait
      dir = -dir
      wait = 8 + rnd(20)
    end
    if not near_player and rnd() < .008 then
      -- randomly pause and turn in the middle of walking
      wait = 15 + rnd(35)
      dir = rnd() < .5 and -1 or 1
    end
  end
end

function beetle_space(b, test_x, test_y)
  local _ENV = b
  local room_x, room_y = test_x - G_room.camera_x, test_y - G_room.camera_y
  if G_sg then
    return abs(test_x - home_x) < 5
  end
  -- tx and ty check along the surface the beetle is attempting to stand on.
  -- note that we switch the beetle's nx/ny to get their walking vector.
  local tx, ty = -ny * 3, nx * 3
  -- check room boundaries
  if room_x < 3 or room_x >= 125 or room_y < 3 or room_y >= 125 then
    return false
  end
  for side = -1, 1, 2 do
    local px, py = test_x + tx * side, test_y + ty * side
    local tile = mget((px + nx * 3) \ 8, (py + ny * 3) \ 8)
    -- beetle must walk onto a solid tile with space around it
    if not fget(tile, FLAG_CLEAR) or mget(px \ 8, py \ 8) != 0 then
      return false
    end
  end
  return true
end

function draw_beetle(b, alert, nx, ny, lift, hide_feet)
  local _ENV = b
  local x, y, c = flr(x), flr(y) - (lift or 0), b.color
  local eyes = (G_time + blink_offset) % 110 >= 4
  for normal = -2, 1 do
    for tangent = -2, 2 do
      if normal != -2 or abs(tangent) != 2 then
        -- draw the body
        pset(x + nx * normal - ny * tangent, y + ny * normal + nx * tangent, eyes and normal == 0 and abs(tangent) == 2 and 7 or c)
      end
    end
  end
  -- prism mode 2 is when the prismatic beetle is riding on the player's back.
  -- no feet required in that case.
  if mode != 2 and not hide_feet then
    -- feet move faster if alert (running from player)
    local step = not lift and wait <= 0 and flr(G_time / (alert and 2 or 4)) % 2 * -dir or 0
    for foot = -1, 1, 2 do
      -- draw the feet
      pset(x + nx * 2 + ny * (foot + step), y + ny * 2 - nx * (foot + step), c)
    end
  end
end

function init_prismatic_beetle(a)
  local _ENV = a
  no_spr, w, h = true, 3, 5
  local px, py = x - .5, y - .5
  -- figure out which way to orient the prismatic beetle.
  -- this is similar to how we place normal beetles.
  for angle = 0, .75, .25 do
    nx, ny = cos(angle), sin(angle)
    x, y = px + nx * 1.5, py + ny * 1.5
    if beetle_space(a, x, y) then
      break
    end
  end
  home_x, home_y, home_room, home_nx, home_ny = x, y, room_index, nx, ny

  -- mode is an enum:
  -- 0: walk, 1: board, 2: ride, 3: fall off, 4: lost, 5: hop off, 6: approach statue, 7: spent
  function a:set_home(respawn)
    x, y, nx, ny, room_index = home_x, home_y, home_nx, home_ny, home_room
    mode, z = 0, 1
    target, is_hidden = nil
    interest = 0
    init_beetle(self)
    if respawn and room_index == G_room.index then
      fx_init_dust_cloud(7, x, y, false, false, G_fx_top)
    end
  end

  a:set_home()

  function a:update()
    -- state machine for the various beetle modes
    local p = G_player
    local carried = p.passenger == self
    if mode > 2 and mode < 5 and room_index != G_room.index then
      -- edge case: if the player leaves the room while beetle is falling off it should go home immediately
      self:set_home()
    end
    if mode == 7 then
      -- beetle is spent at a statue and the statue has disappeared
      if not G_sg and mget(target % 128, target \ 128) == 0 then
        destroy = true
      end
      return
    end
    if not carried and mode < 5 and room_index != G_room.index then
      -- player isn't in the room with the beetle and it's not activating a statue
      return
    end
    if mode == 3 then
      -- fall off -> lost
      timer += 1
      if timer >= 25 then
        self:set_lost()
        return
      end
      dx *= .98
      dy = min(2.5, dy + .18)
      x, y = x + dx, y + dy
    elseif mode == 4 then
      -- lost -> home
      timer -= 1
      if timer == 0 then
        self:set_home(true)
      end
    elseif carried then
      if p.is_hidden then
        return
      end
      local ox = p.spr_flip_x and 3 or -4
      room_index = G_room.index
      if mode == 1 then
        -- beetle is moving onto the player's back (boarding)
        timer -= 1
        -- lerp onto the player's back
        x, y = p.x + ox + (board_x - ox) * timer / 8, p.y - 1 + (board_y + 1) * timer / 8
        -- now we can calculate distance remaining
        local vx, vy = p.x - x, p.y - y
        -- figure out which way the beetle should face as they're moving toward the player
        nx, ny = 0, sgn(vy)
        if abs(vx) > abs(vy) then
          nx, ny = sgn(vx), 0
        end
        if timer == 0 then
          -- boarding -> carried
          mode = 2
        end
        return
      end
      -- beetle is riding on the player
      x, y = p.x + ox, p.y - 1
      local cell
      if not G_sg and not p.is_drill and p:is_grounded() then
        -- player is walking in the overworld so we can look for statues
        local cy = p.y \ 8
        for cx = (p.x - p.w - 5) \ 8, (p.x + p.w + 5) \ 8 do
          local k = cx + cy * 128
          if is_statue(mget(cx, cy)) and not G_tile_traces[k] then
            -- we found a statue
            cell = k
            break
          end
        end
      end
      -- the player has to stand by the statue for a moment before the beetle jumps off
      interest = cell and interest + 1 or 0
      if interest >= PRISM_INTEREST_T then
        -- carried -> hop off
        x, target, is_hidden = p.x, cell, nil
        -- feet face down (nx,ny)
        mode, timer, z, nx, ny, wait = 5, 0, 4, 0, 1, 1
        hop_y, land_y = y, cel_mid(cell \ 128) + 1
        p.passenger = nil
        fx_init_bubble_pop(x, y)
        fx_init_dust_single(7, x, y, true)
        fx_init_dust_single(fx_prism_color(), x, y - 2, true)
        set_screen_shake(0, -2, 5)
        sfx(SFX_PACKED, -1, 15, 12)
      end
    elseif mode > 4 then
      if G_sg then
        return
      end
      -- if the player somehow gets two beetles to the same statue
      -- at almost the same time, lose one of them.
      -- i'm pretty certain this is impossible but just in case.
      -- the G_tile_traces check in the statue search above is for a similar reason.
      if G_tile_traces[target] then
        self:set_lost()
        return
      end
      if mode == 5 then
        -- ok! beetle is hopping off
        timer += 1
        local progress = min(1, timer / 18)
        -- parabola math
        y = hop_y + (land_y - hop_y) * progress - 40 * progress * (1 - progress)
        if progress == 1 then
          -- beetle landed. hop off -> approach
          mode, wait = 6, 0
          fx_init_dust_cloud(7, x, y + 2, false, true)
        end
      else
        -- beetle is approaching the statue
        local tile = mget(target % 128, target \ 128)
        local tx = cel_mid(target % 128) - (tile == STATUE_ALT_TILE and 1 or 0)
        dir = sgn(tx - x)
        x += mid(-.25, .25, tx - x)
        if x == tx then
          -- made it. change state and clear the statue wall,
          mode, wait = 7, 1
          sfx(SFX_STATUE)
          p:clear_statue_tiles(target % 128, target \ 128)
        end
      end
    else
      -- just a normal beetle walking
      update_beetle(self)
    end
  end

  function a:draw()
    if mode == 3 and timer > 4 and timer \ 2 % 2 == 0 then
      -- flash while falling off
      return
    end
    color = fx_prism_color()
    local draw_nx, draw_ny = nx, ny
    if mode == 2 then
      -- use the player's facing direction when riding on the player
      draw_nx, draw_ny = G_player.spr_flip_x and -1 or 1, 0
    elseif mode == 3 then
      -- flip around when falling off
      local angle = (toss_face < 0 and .5 or 0) - toss_face * (timer \ 3) / 4
      draw_nx, draw_ny = cos(angle), sin(angle)
    end
    draw_beetle(self, mode != 0, draw_nx, draw_ny)
  end

  function a:set_boarding()
    local p = G_player
    if mode != 0 or p.passenger or p.is_hidden or p.is_launched then
      return
    end
    mode, timer, is_hidden, wait = 1, 8, true, 0
    board_x, board_y, room_index = x - p.x, y - p.y, G_room.index
    p.passenger = self
    G_freeze = PRISM_PICKUP_PAUSE
    set_screen_shake()
    play_eep()
  end

  function a:set_lost()
    mode, timer, is_hidden, target = 4, 24, true
    fx_init_dust_cloud(fx_prism_color(), x, y, false, true, G_fx_top)
  end

end

function set_prismatic_tossed(player)
  local b = player.passenger
  if b then
    b.mode, b.is_hidden = 3, nil
    b.toss_face = player.spr_flip_x and -1 or 1
    b.dx, b.dy, b.timer, b.wait, b.z = -b.toss_face * .45, -1.95, 0, 1, 5
    b.room_index = G_room.index
    play_eep()
  end
  player.passenger = nil
end

-- effects. this game (and moss moss) uses a relatively small set of visual fx.
-- nearly everything in the game is a bubble pop, a dust mote/cloud (including sparkles),
-- or a solid white flash. in general i think a small fx library like this is
-- important for giving the game its visual style and identity.
function fx_prism_color(off)
  -- cycle through colors 8-12
  return flr(t() * 10 + (off or 0)) % 5 + 8
end

function fx_lava_death(p, done)
  -- red flash when launcher hits lava
  local x, y = p.x, p.y
  fx_timed(G_fx_top, 4, function(n)
    circfill(x, y, P_LAUNCH_RADIUS + 3, n % 2 == 0 and 7 or 8)
  end)
  add_delayed_coro(function()
    fx_init_bubble_pop(p.x, p.y, 8, false, done)
    fx_init_dust_cloud(8, p.x, p.y + 4, false, false, G_fx_top)
  end, 4)
end

function fx_gem_pal(off, a)
  -- shade gems of various colors and make them sparkle. note that blue is actually
  -- a recolored red gem so that when we palswap to make the blue gem sparkle we
  -- don't affect the outer glass box.
  local yellow = a == GEM_YELLOW_TILE
  local light, shade = a == GEM_RED_TILE and 8 or yellow and 10 or 12, a == GEM_RED_TILE and 2 or yellow and 9 or 15
  local shine = off and (G_time + off * 3) % 36 < 6
  pal(8, shine and 7 or light)
  pal(2, shine and light or shade)
  pal(10, yellow and shine and 7 or 10)
  pal(9, yellow and shine and 10 or 9)
end

-- bake these dust positioning numbers in to save tokens
local dust_data = split '-1,1,-1,1.5,0.5,2,1,2.5,-2.25,-1,2,4,6,7,13,7'

function fx_init_dust_single(c, x, y, sm, target)
  local dx, dy = rnd(.1) - .05, -rnd(.2) - .05
  fx_timed(target or G_fx, flr(rnd(40 / 3) + 15), function(n)
    x += dx
    y += dy
    circfill(x, y, dust_data[min((n - 1) \ 5, 3) * 2 + (sm and 1 or 2)], c)
  end)
end

function fx_init_dust_cloud(color, x, y, is_vertical, is_small, target, prism_offset)
  for i = 1, 4 do
    if is_vertical then
      y += dust_data[i + 8]
    else
      x += dust_data[i + 8]
    end
    local c = prism_offset and fx_prism_color(prism_offset + i) or color or dust_data[i + 12]
    fx_init_dust_single(c, x, y, is_small, target)
  end
end

function fx_spark(x, y, r, p, c)
  if rnd() < p then
    fx_init_dust_single(c, x + rnd(r) - r / 2, y + rnd(r) - r / 2, true, G_fx_top)
  end
end

function fx_slam_sparks(x, y, dx, dy)
  for i = 1, 4 do
    local d = rnd(9) + 2
    fx_spark(x - dx * d / 6, y - dy * d / 6, 5, 1, 7)
  end
end

function fx_spend(sx, sy, tx, ty, kind)
  -- animation for player spending gems at a creature
  set_screen_shake()
  fx_init_bubble_pop(sx, sy, 7, false)
  fx_timed(G_fx_top, SPEND_T, function(n)
    -- hold for 10 frames then accelerate to the target
    local progress = max(0, (SPEND_T - 9 - n) / (SPEND_T - 10)) ^ 2
    fx_gem_pal(nil, kind)
    if n > SPEND_T - 6 then
      pal_full(7, 0)
    end
    spr(GEM_SPR, sx + (tx - sx) * progress - 4, sy + (ty - sy) * progress - 4)
    reset_pal()
  end)
end

function fx_glass_flash(cx, cy, target)
  cx *= 8
  cy *= 8
  fx_timed(target or G_fx, GLASS_FLASH_T, function()
    rectfill(cx, cy, cx + 7, cy + 7, 7)
  end)
end

function fx_tile_burst(cx, cy, stargate_reveal, prismatic)
  local px, py = cel_mid(cx), cel_mid(cy)
  if stargate_reveal then
    -- primary colors only
    local c = 8 + G_time % 3 * 2
    fx_init_dust_cloud(c, px, py, false, false, G_fx_top)
    fx_blast_flash(px, py, 6, c)
    fx_init_bubble_pop(px, py, c)
    play_impact()
  else
    local offset = prismatic and cx + cy
    fx_init_dust_cloud(fx_prism_color(), px, py, false, false, G_fx_top, offset)
    fx_init_dust_single(fx_prism_color(offset or 1), px - 2, py, true, G_fx_top)
    if not prismatic then
      fx_init_dust_single(fx_prism_color(2), px + 2, py - 1, true, G_fx_top)
    end
  end
end

function fx_blast_flash(px, py, r, c, frames)
  fx_timed(G_fx_top, frames or 2, function()
    circfill(px, py, r, c or 7)
  end)
end

local reverse_frames, reverse_acceleration = 6, 1.5
local spiral_start_radius = 19
local spiral_full_growth = reverse_acceleration ^ reverse_frames - 1

function fx_init_bubble_pop(x, y, c, rev, done, target)
  local r, s = rev and 8 or 0, rev and -.38 or 3.85
  fx_timed(target or (rev ~= nil and G_fx_top or G_fx), rev and reverse_frames or BUBBLE_POP_T, function(n)
    r += s
    s *= rev and reverse_acceleration or .62
    local dot_radius = (rev or n > 5) and 1 or .8
    fx_draw_bubble_pop(x, y, c, nil, r, dot_radius)
  end, done)
end

function fx_draw_bubble_pop(x, y, c, spiral_frames, r, dot_radius)
  -- why 2pi here: i first implemented this ring effect incorrectly in moss moss using standard
  -- radians rather than pico8's implementation. that resulted in an imperfect ring which looked
  -- fun and playful, so i kept it. and now i like it so much that i ported it here too.
  local angle, spacing = 0, 6.283
  if spiral_frames then
    local progress = 1 - spiral_frames / ROOM_CLEAR_WAVE_T
    local growth = reverse_acceleration ^ (reverse_frames * progress) - 1
    r = spiral_start_radius * (1 - growth / spiral_full_growth)
    angle, spacing, dot_radius = progress / 2, 1, 1
  end
  for i = 1, 8 do
    local a = (i - 1) / 8 * spacing + angle
    circfill(x + cos(a) * r, y + sin(a) * r, dot_radius, c == true and fx_prism_color(i) or c or 7)
  end
end

function fx_timed(target, frames, draw, done)
  local function tick()
    draw(frames)
    frames -= 1
    if frames <= 0 then
      del(target, tick)
      if done then
        done()
      end
    end
  end

  add(target, tick)
end

local rest_t, blink_start = 0, 0

function draw_hud()
  rest_t = G_player.state == STATE_STAND and rest_t + 1 or 0
  local world_clear_timer = not G_sg and G_world_clear_hud_timer
  -- show the hud when the player is in the launcher or when they're grounded and idle.
  if not world_clear_timer and (not G_player.is_launched and not G_sg and rest_t < 3 or G_room.index == ROOM_INTRO) then
    blink_start = G_time + 1
    return
  end
  local left, top, right, bottom = hud_bounds()
  if (world_clear_timer or 0) <= BUBBLE_POP_T then
    draw_hud_rooms(left, top, right, bottom, world_clear_timer)
  end
  if (world_clear_timer or 0) > 0 then
    draw_world_clear_hud_fx(left, top, right, bottom, world_clear_timer)
  end
end

function hud_bounds()
  -- show the hud in the left/right corner opposite the player
  -- in order to give the player the best possible view of the room
  local sx, sy = G_camera_x + (G_player.x - G_camera_x < 64 and 115 or 2), G_camera_y + 2
  return sx - 1, sy - 1, sx + 11, sy + 23
end

function draw_hud_rooms(left, top, right, bottom, world_clear)
  -- make the hud cycle through the prism more slowly
  -- than if we were to use fx_prism_color()
  local prism = G_time \ 4 % 5 + 8
  rectfill(left, top, right, bottom, 0)
  rect(left, top, right, bottom, world_clear and 7 or G_room.is_done and prism or 0)
  for room in all(G_rooms) do
    local col, row = room.index % 4, room.index \ 8 + (room.index & 4)
    local x, y = left + 1 + col * 3, top + 1 + row * 3
    local flash = not world_clear and (room.index == G_room.flash_room or room.index == G_room.index and (G_time - blink_start) % 60 < 30)
    local revealed = room.is_done and (not G_sg or G_sg_lit[room.index + 1])
    rectfill(x, y, x + 1, y + 1, flash and 7 or revealed and prism or room.is_visited and 13 or 1)
  end
end

function add_coro(coro)
  add(G_coros, cocreate(coro))
end

function add_delayed_coro(fn, delay)
  add_coro(function()
    for i = 1, delay do
      yield()
    end
    fn()
  end)
end

function play_coros()
  -- G_deferrable_coro_limit budgets specific coroutines.
  -- this reduces cpu for the screens with many bouncers.
  G_deferrable_coro_limit = 16
  for i = #G_coros, 1, -1 do
    local c = G_coros[i]
    if costatus(c) == "dead" then
      deli(G_coros, i)
    else
      coresume(c)
    end
  end
end

function noop()
end

function prism_text(str)
  local text = ""
  for i = 1, #str do
    -- build \f{color}{character} to recolor each character inline
    text ..= chr(12, ord("89abc", fx_prism_color(i) - 7), ord(str, i))
  end
  -- set color back to white to close the prismatic string
  return text .. "\f7"
end

function print_prism_title(str, x, y, gray)
  local face = gray and "\fd" .. str or prism_text(str)
  -- draw text and drop shadow in one pass
  print("\^w\^t\^h\|h\f1" .. str .. "\^g" .. face, G_camera_x + x, G_camera_y + y)
end

function play_impact(thud)
  -- multiple sfx are packed into one sfx slot to free bytecode space
  sfx(SFX_PACKED, -1, (thud and 3 or 0) + flr(rnd(3)), 1)
end

function play_eep()
  sfx(SFX_PACKED, -1, 15, 7)
end

function play_jump()
  local variant = flr(rnd(2))
  sfx(SFX_PACKED, -1, 6 + 5 * variant, 5 - variant)
end

function pal_full(c, from)
  for i = from or 1, 15 do
    pal(i, c)
  end
end

function reset_pal()
  pal()
  -- royal blue
  pal(15, 140, 1)
  -- brown to orange
  pal(4, 137, 1)
  -- dark red
  pal(2, 136, 1)
end

-- route writes to the _ENV table unless we're writing to a global
_env_mt = {__index = _ENV, __newindex = function(tbl, key, value)
  rawset((sub(key, 1, 2) == "G_" and _ENV or tbl), key, value)
end}

function cel_mid(c)
  return c * 8 + 4
end

function is_statue(t)
  return t >= STATUE_TILE and t <= STATUE_ALT3_TILE
end

function set_screen_shake(x, y, frames)
  G_shake_frames, G_shake_intensity_x, G_shake_intensity_y = frames or 2, -(x or 0), -(y or 1)
end

function do_screen_shake()
  G_shake_frames = max(G_shake_frames - 1)
  local s = G_shake_frames > 0 and G_shake_frames % 2 * 2 - 1 or 0
  camera(G_camera_x + s * G_shake_intensity_x, G_camera_y + s * G_shake_intensity_y)
  -- this exponential decay for the larger screenshakes
  G_shake_intensity_x *= .65
  G_shake_intensity_y *= .65
end

function wait_frames(frames)
  for i = 1, frames do
    yield()
  end
end

function chirp_sfx()
  sfx(SFX_CHIMES, -1, 16, 3)
end
