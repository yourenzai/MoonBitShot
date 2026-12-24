///|
/// 地图大小（像素）。整个游戏世界就这么大，没有相机。
let field_w : Double = 960.0

///|
let field_h : Double = 540.0

///|
/// 整个游戏状态都装在这一个 struct 里。
priv struct Game {
  mut player : Player
  enemies : Array[Enemy]
  bullets : Array[Projectile]
  pending_bullets : Array[PendingBullet]
  orbs : Array[Orb]
  mut rng : Rng
  mut elapsed : Double
  mut kills : Int32
  mut spawn_timer : Double
  mut is_level_up : Bool
  mut is_game_over : Bool
  choices : Array[Upgrade]
}

///|
fn Game::new() -> Game {
  {
    player: Player::new(field_w / 2.0, field_h / 2.0),
    enemies: [],
    bullets: [],
    pending_bullets: [],
    orbs: [],
    rng: Rng::new(20261210),
    elapsed: 0.0,
    kills: 0,
    spawn_timer: 0.0,
    is_level_up: false,
    is_game_over: false,
    choices: [],
  }
}

///|
/// 全局唯一的一份游戏状态。包被 JS 加载时执行一次。
let game : Game = Game::new()

///|
fn Game::reset(self : Game, seed : Int32) -> Unit {
  self.player = Player::new(field_w / 2.0, field_h / 2.0)
  self.enemies.clear()
  self.bullets.clear()
  self.pending_bullets.clear()
  self.orbs.clear()
  self.rng = Rng::new(seed)
  self.elapsed = 0.0
  self.kills = 0
  self.spawn_timer = 0.0
  self.is_level_up = false
  self.is_game_over = false
  self.choices.clear()
}

///|
/// 一个逻辑步。dt 是"距离上一帧过了多少秒"。
fn Game::step(
  self : Game,
  dt : Double,
  up : Bool,
  down : Bool,
  left : Bool,
  right : Bool,
) -> Unit {
  if self.is_game_over || self.is_level_up {
    return
  }
  // 切到别的标签页再切回来，dt 会变成几十秒
  let dt = if dt > 0.05 { 0.05 } else { dt }
  let prev_elapsed = self.elapsed
  self.elapsed = self.elapsed + dt
  // 伤害保护：在 30、60、90… 秒整点触发 2 秒无敌。
  if self.player.damage_protection {
    let prev_tick = (prev_elapsed / 30.0).to_int()
    let now_tick = (self.elapsed / 30.0).to_int()
    if now_tick > prev_tick {
      self.player.protection_left = 2.0
    }
  }
  self.player.update(dt, up, down, left, right)
  self.spawn_enemies(dt)
  self.update_enemies(dt)
  self.update_weapon(dt)
  self.update_pending_bullets(dt)
  self.update_bullets(dt)
  self.update_spin(dt)
  self.update_orbs(dt)
  if self.player.hp <= 0.0 {
    self.is_game_over = true
  }
}

///|
/// 难度曲线：刷新间隔越来越短，同时同屏数量变多。
fn Game::spawn_enemies(self : Game, dt : Double) -> Unit {
  self.spawn_timer = self.spawn_timer - dt
  if self.spawn_timer > 0.0 {
    return
  }
  let interval = 2.00 - self.elapsed * 0.008
  self.spawn_timer = if interval < 0.90 { 0.90 } else { interval }
  // 血量不随时间成长，难度通过每次增加刷新数量来叠加。
  let batch = 1 + (self.elapsed / 40.0).to_int()
  let hp = 20.0
  for _i = 0; _i < batch; _i = _i + 1 {
    self.spawn_enemy_at_edge(Slime, hp)
  }
  // 每次刷怪有 20% 概率额外生成一只大史莱姆。
  if self.rng.below(5) == 0 {
    self.spawn_enemy_at_edge(BigSlime, hp)
  }
  // 每次刷怪有 20% 概率额外生成一只绿色史莱姆。
  if self.rng.below(5) == 0 {
    self.spawn_enemy_at_edge(GreenSlime, hp)
  }
}

///|
/// 在玩家周围 480 像素的圈上随机取一个出生点，并夹回地图边界内。
fn Game::spawn_enemy_at_edge(
  self : Game,
  kind : EnemyKind,
  hp : Double,
) -> Unit {
  let radius = match kind {
    Slime => 12.0
    BigSlime => 12.0 * 3.0
    GreenSlime => 12.0
  }
  let angle = self.rng.range(0.0, 6.283185307)
  let dist = 480.0
  let mut x = self.player.x + @math.cos(angle) * dist
  let mut y = self.player.y + @math.sin(angle) * dist
  // 出生点可能落到地图外，按敌人半径夹回边界内
  if x < radius {
    x = radius
  }
  if x > field_w - radius {
    x = field_w - radius
  }
  if y < radius {
    y = radius
  }
  if y > field_h - radius {
    y = field_h - radius
  }
  match kind {
    Slime => self.enemies.push(Enemy::new(x, y, hp, slime_speed))
    BigSlime => self.enemies.push(Enemy::new_big(x, y, hp))
    GreenSlime => self.enemies.push(Enemy::new_green_slime(x, y, hp))
  }
}

///|
fn Game::update_enemies(self : Game, dt : Double) -> Unit {
  for i = 0; i < self.enemies.length(); i = i + 1 {
    self.enemies[i].update(dt, self.player)
  }
}

///|
fn Game::update_bullets(self : Game, dt : Double) -> Unit {
  // 倒序遍历：删元素不影响还没遍历到的下标
  let mut i = self.bullets.length() - 1
  while i >= 0 {
    let b = self.bullets[i]
    b.update(dt)
    let mut remove_bullet = b.is_dead()
    let mut j = self.enemies.length() - 1
    while j >= 0 && !remove_bullet {
      let e = self.enemies[j]
      if hits(b.x, b.y, b.radius, e.x, e.y, e.radius) {
        remove_bullet = true
        if e.take_damage(b.damage) {
          ignore(self.enemies.remove(j))
          self.kills = self.kills + 1
          self.orbs.push(Orb::new(e.x, e.y, e.exp_value))
          if self.player.heal_on_kill && self.rng.below(100) < 2 {
            self.player.heal(1.0)
          }
        }
      }
      j = j - 1
    }
    if remove_bullet {
      ignore(self.bullets.remove(i))
    }
    i = i - 1
  }
}

///|
fn Game::update_orbs(self : Game, dt : Double) -> Unit {
  let p = self.player
  let mut i = self.orbs.length() - 1
  while i >= 0 {
    let o = self.orbs[i]
    // 经验球慢慢飘向玩家，省得玩家到处捡
    let dx = p.x - o.x
    let dy = p.y - o.y
    let len = (dx * dx + dy * dy).sqrt()
    if len > 0.0001 {
      let pull = 260.0 * dt
      if len > pull {
        o.x = o.x + dx / len * pull
        o.y = o.y + dy / len * pull
      }
    }
    if hits(o.x, o.y, 10.0, p.x, p.y, p.radius) {
      ignore(self.orbs.remove(i))
      if p.gain_exp(o.value) {
        self.roll_choices()
      }
    }
    i = i - 1
  }
}

///|
/// 升级时抽三个选项。攻击力和攻击速度达到 Lv3 后不再出现；
/// 三连发和散弹各自有 35% 概率出现（未处于该模式时），
/// 两者可反复出现并互相替换，优先把特殊技能放进选项中。
fn Game::roll_choices(self : Game) -> Unit {
  let base : Array[Upgrade] = []
  if self.player.attack_level < 3 {
    base.push(Upgrade::AttackUp)
  }
  if !self.player.heal_on_kill {
    base.push(Upgrade::HpUp)
  }
  if self.player.haste_level < 3 {
    base.push(Upgrade::HasteUp)
  }
  if self.player.spin_level < 3 {
    base.push(Upgrade::SpinShot)
  }
  if !self.player.damage_protection {
    base.push(Upgrade::DamageProtection)
  }
  if self.player.max_hp_level < 5 {
    base.push(Upgrade::MaxHpUp)
  }
  let specials : Array[Upgrade] = []
  if !self.player.triple_shot && self.rng.below(100) < 35 {
    specials.push(Upgrade::TripleShot)
  }
  if !self.player.scatter_shot && self.rng.below(100) < 35 {
    specials.push(Upgrade::ScatterShot)
  }
  self.choices.clear()
  for i = 0; i < specials.length(); i = i + 1 {
    self.choices.push(specials[i])
  }
  let mut i = base.length() - 1
  while i > 0 {
    let j = self.rng.below(i + 1)
    let tmp = base[i]
    base[i] = base[j]
    base[j] = tmp
    i = i - 1
  }
  let mut k = 0
  while self.choices.length() < 3 && k < base.length() {
    self.choices.push(base[k])
    k = k + 1
  }
  if self.choices.length() == 0 {
    self.is_level_up = false
    return
  }
  let mut i = self.choices.length() - 1
  while i > 0 {
    let j = self.rng.below(i + 1)
    let tmp = self.choices[i]
    self.choices[i] = self.choices[j]
    self.choices[j] = tmp
    i = i - 1
  }
  self.is_level_up = true
}

///|
/// 玩家选了第 idx 个选项（0/1/2）。选完游戏继续。
fn Game::choose(self : Game, idx : Int32) -> Unit {
  if !self.is_level_up {
    return
  }
  if idx < 0 || idx >= self.choices.length() {
    return
  }
  self.choices[idx].apply(self.player)
  self.choices.clear()
  self.is_level_up = false
}
