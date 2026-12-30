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
  enemy_bullets : Array[EnemyBullet]
  orbs : Array[Orb]
  mut rng : Rng
  mut elapsed : Double
  mut kills : Int32
  mut spawn_timer : Double
  mut is_level_up : Bool
  mut pending_level_ups : Int32
  mut is_game_over : Bool
  mut has_reward : Bool
  mut reward_text : String
  mut reward_choice : Upgrade
  mut aim_active : Bool
  mut aim_x : Double
  mut aim_y : Double
  choices : Array[Upgrade]
}

///|
fn Game::new() -> Game {
  {
    player: Player::new(field_w / 2.0, field_h / 2.0),
    enemies: [],
    bullets: [],
    pending_bullets: [],
    enemy_bullets: [],
    orbs: [],
    rng: Rng::new(20261210),
    elapsed: 0.0,
    kills: 0,
    spawn_timer: 0.0,
    is_level_up: false,
    pending_level_ups: 0,
    is_game_over: false,
    has_reward: false,
    reward_text: "",
    reward_choice: Upgrade::AttackUp,
    aim_active: false,
    aim_x: 0.0,
    aim_y: 0.0,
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
  self.enemy_bullets.clear()
  self.orbs.clear()
  self.rng = Rng::new(seed)
  self.elapsed = 0.0
  self.kills = 0
  self.spawn_timer = 0.0
  self.is_level_up = false
  self.pending_level_ups = 0
  self.is_game_over = false
  self.has_reward = false
  self.reward_text = ""
  self.reward_choice = Upgrade::AttackUp
  self.aim_active = false
  self.aim_x = 0.0
  self.aim_y = 0.0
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
  if self.is_game_over || self.is_level_up || self.has_reward {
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
  self.update_enemy_bullets(dt)
  self.update_orbs(dt)
  if self.player.hp <= 0.0 {
    self.is_game_over = true
  }
}

///|
/// 难度曲线：刷新间隔固定为 2 秒，同屏数量随时间变多。
fn Game::spawn_enemies(self : Game, dt : Double) -> Unit {
  self.spawn_timer = self.spawn_timer - dt
  if self.spawn_timer > 0.0 {
    return
  }
  self.spawn_timer = 2.0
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
  // 每次刷怪有 20% 概率额外生成一只蓝色史莱姆。
  if self.rng.below(5) == 0 {
    self.spawn_enemy_at_edge(BlueSlime, hp)
  }
  // 每次刷怪有 5% 概率生成奖励怪（金色/银色二选一）；场上已有奖励怪时不刷新。
  if !self.has_reward_enemy() && self.rng.below(100) < 5 {
    if self.rng.below(2) == 0 {
      self.spawn_enemy_at_edge(GoldenSlime, hp)
    } else {
      self.spawn_enemy_at_edge(SilverSlime, hp)
    }
  }
}

///|
/// 在玩家周围 360~480 像素内随机取一个出生点；丢弃地图外的点并重试，
/// 极端情况回退到地图内远离玩家的点，避免把怪夹到玩家身边。
fn Game::spawn_enemy_at_edge(
  self : Game,
  kind : EnemyKind,
  hp : Double,
) -> Unit {
  let radius = match kind {
    Slime => slime_radius
    BigSlime => slime_radius * 3.0
    GreenSlime => slime_radius
    BlueSlime => slime_radius
    GoldenSlime => golden_radius
    SilverSlime => slime_radius
  }
  let min_x = radius
  let max_x = field_w - radius
  let min_y = radius
  let max_y = field_h - radius
  let mut x = 0.0
  let mut y = 0.0
  let mut placed = false
  let mut tries = 0
  while tries < 40 && !placed {
    let angle = self.rng.range(0.0, 6.283185307)
    let dist = self.rng.range(360.0, 480.0)
    let cx = self.player.x + @math.cos(angle) * dist
    let cy = self.player.y + @math.sin(angle) * dist
    if cx >= min_x && cx <= max_x && cy >= min_y && cy <= max_y {
      x = cx
      y = cy
      placed = true
    }
    tries = tries + 1
  }
  if !placed {
    // 玩家在角落等失败情况：在地图内随机取点，保证离玩家至少 260 像素。
    let min_dist_sq = 260.0 * 260.0
    tries = 0
    while tries < 80 && !placed {
      let cx = self.rng.range(min_x, max_x)
      let cy = self.rng.range(min_y, max_y)
      let dx = cx - self.player.x
      let dy = cy - self.player.y
      if dx * dx + dy * dy >= min_dist_sq {
        x = cx
        y = cy
        placed = true
      }
      tries = tries + 1
    }
  }
  if !placed {
    // 最终兜底：选离玩家更远的对角安全位置
    x = if self.player.x < field_w / 2.0 { max_x } else { min_x }
    y = if self.player.y < field_h / 2.0 { max_y } else { min_y }
  }
  match kind {
    Slime => self.enemies.push(Enemy::new(x, y, hp, slime_speed))
    BigSlime => self.enemies.push(Enemy::new_big(x, y, hp))
    GreenSlime => self.enemies.push(Enemy::new_green_slime(x, y, hp))
    BlueSlime => self.enemies.push(Enemy::new_blue_slime(x, y, hp))
    GoldenSlime => self.enemies.push(Enemy::new_golden(x, y, hp))
    SilverSlime => self.enemies.push(Enemy::new_silver(x, y, hp))
  }
}

///|
fn Game::update_enemies(self : Game, dt : Double) -> Unit {
  let p = self.player
  for i = 0; i < self.enemies.length(); i = i + 1 {
    let e = self.enemies[i]
    e.update(dt, p)
    if e.kind is BlueSlime {
      e.shoot_cooldown = e.shoot_cooldown - dt
      if e.shoot_cooldown <= 0.0 {
        e.shoot_cooldown = blue_fire_interval
        let dx = p.x - e.x
        let dy = p.y - e.y
        let len = (dx * dx + dy * dy).sqrt()
        if len > 0.0001 {
          self.enemy_bullets.push(
            EnemyBullet::new(
              e.x,
              e.y,
              dx / len * blue_bullet_speed,
              dy / len * blue_bullet_speed,
              e.damage,
            ),
          )
        }
      }
    } else if e.kind is GoldenSlime {
      // 金色史莱姆不追玩家，只在地图内随机乱串并撞墙反弹。
      e.wander_timer = e.wander_timer - dt
      if e.wander_timer <= 0.0 {
        e.wander_timer = self.rng.range(0.6, 1.8)
        let angle = self.rng.range(0.0, 6.283185307)
        e.wander_dx = @math.cos(angle)
        e.wander_dy = @math.sin(angle)
      }
      let margin = e.radius
      let mut nx = e.x + e.wander_dx * e.speed * dt
      let mut ny = e.y + e.wander_dy * e.speed * dt
      if nx < margin || nx > field_w - margin {
        e.wander_dx = -e.wander_dx
        nx = e.x + e.wander_dx * e.speed * dt
      }
      if ny < margin || ny > field_h - margin {
        e.wander_dy = -e.wander_dy
        ny = e.y + e.wander_dy * e.speed * dt
      }
      if nx < margin {
        nx = margin
      }
      if nx > field_w - margin {
        nx = field_w - margin
      }
      if ny < margin {
        ny = margin
      }
      if ny > field_h - margin {
        ny = field_h - margin
      }
      e.x = nx
      e.y = ny
    }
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
          self.kill_enemy(j)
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
      let gained = p.gain_exp(o.value)
      if gained > 0 {
        self.pending_level_ups = self.pending_level_ups + gained
        self.roll_choices()
        if self.is_level_up {
          return
        }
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
    self.pending_level_ups = 0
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
  if self.pending_level_ups > 0 {
    self.pending_level_ups = self.pending_level_ups - 1
  }
  if self.pending_level_ups > 0 {
    self.roll_choices()
  } else {
    self.is_level_up = false
  }
}

///|
/// 击杀一个敌人：移除、统计、掉经验；金色史莱姆额外触发随机技能奖励。
fn Game::kill_enemy(self : Game, index : Int32) -> Unit {
  let e = self.enemies[index]
  ignore(self.enemies.remove(index))
  self.kills = self.kills + 1
  if e.exp_value > 0 {
    self.orbs.push(Orb::new(e.x, e.y, e.exp_value))
  }
  if e.kind is GoldenSlime {
    self.grant_reward()
  }
  if self.player.heal_on_kill && self.rng.below(100) < 2 {
    self.player.heal(1.0)
  }
}

///|
/// 场上是否已经存在奖励怪（金色或银色史莱姆）。
fn Game::has_reward_enemy(self : Game) -> Bool {
  let mut found = false
  for i = 0; i < self.enemies.length(); i = i + 1 {
    let kind = self.enemies[i].kind_id()
    if kind == 4 || kind == 5 {
      found = true
    }
  }
  found
}

///|
/// 金色史莱姆奖励：从当前可获得的强化里随机选一个并直接应用。
fn Game::grant_reward(self : Game) -> Unit {
  let p = self.player
  let pool : Array[Upgrade] = []
  if p.attack_level < 3 {
    pool.push(Upgrade::AttackUp)
  }
  if !p.heal_on_kill {
    pool.push(Upgrade::HpUp)
  }
  if p.haste_level < 3 {
    pool.push(Upgrade::HasteUp)
  }
  if p.spin_level < 3 {
    pool.push(Upgrade::SpinShot)
  }
  if !p.damage_protection {
    pool.push(Upgrade::DamageProtection)
  }
  if p.max_hp_level < 5 {
    pool.push(Upgrade::MaxHpUp)
  }
  if !p.triple_shot {
    pool.push(Upgrade::TripleShot)
  }
  if !p.scatter_shot {
    pool.push(Upgrade::ScatterShot)
  }
  if pool.length() == 0 {
    self.reward_text = "强化已全部满级"
    self.reward_choice = Upgrade::AttackUp
  } else {
    let up = pool[self.rng.below(pool.length())]
    let text = up.name(p)
    self.reward_choice = up
    self.reward_text = text
  }
  self.has_reward = true
}

///|
/// 接受金色史莱姆奖励：应用暂存的随机强化并关闭奖励弹层。
fn Game::accept_reward(self : Game) -> Unit {
  if !self.has_reward {
    return
  }
  self.reward_choice.apply(self.player)
  self.has_reward = false
  self.reward_text = ""
}

///|
/// 拒绝金色史莱姆奖励：不应用强化并关闭奖励弹层。
fn Game::reject_reward(self : Game) -> Unit {
  self.has_reward = false
  self.reward_text = ""
}

///|
/// 更新蓝色史莱姆的远程弹幕：命中玩家或出界后移除。
fn Game::update_enemy_bullets(self : Game, dt : Double) -> Unit {
  let p = self.player
  let mut i = self.enemy_bullets.length() - 1
  while i >= 0 {
    let b = self.enemy_bullets[i]
    b.update(dt)
    let mut remove = b.is_dead()
    if !remove && hits(b.x, b.y, b.radius, p.x, p.y, p.radius) {
      remove = true
      p.take_damage(b.damage)
    }
    if remove {
      ignore(self.enemy_bullets.remove(i))
    }
    i = i - 1
  }
}
