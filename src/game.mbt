///|
/// 地图大小（像素）。整个游戏世界就这么大，没有相机。
let field_w : Double = 960.0

///|
let field_h : Double = 540.0

///|
/// 坐标是否位于地图范围内（用于判定地图外敌人不可被选中/命中）。
fn in_map(x : Double, y : Double) -> Bool {
  x >= 0.0 && x <= field_w && y >= 0.0 && y <= field_h
}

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
  // 场上无奖励怪时：每次刷怪 2% 概率出金色史莱姆、5% 概率出银色史莱姆（互斥，只出一只）。
  if !self.has_reward_enemy() {
    let reward_roll = self.rng.below(100)
    if reward_roll < 2 {
      self.spawn_enemy_at_edge(GoldenSlime, hp)
    } else if reward_roll < 7 {
      self.spawn_enemy_at_edge(SilverSlime, hp)
    }
  }
}

///|
/// 在地图四条边的外侧按周长随机取一个出生点，让敌人从地图外走进来；
/// 出生点距离玩家至少 260 像素，否则重试，最终回退到最远的外侧角落。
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
  let horizontal = field_w
  let vertical = field_h
  let perimeter = 2.0 * (horizontal + vertical)
  let pad = radius + 20.0
  let min_dist_sq = 260.0 * 260.0
  let mut x = 0.0
  let mut y = 0.0
  let mut placed = false
  let mut tries = 0
  while tries < 60 && !placed {
    let pick = self.rng.range(0.0, perimeter)
    let mut cx = 0.0
    let mut cy = 0.0
    if pick < horizontal {
      // 地图上方的外侧
      cx = pick
      cy = -pad
    } else if pick < horizontal * 2.0 {
      // 地图下方的外侧
      cx = pick - horizontal
      cy = field_h + pad
    } else if pick < horizontal * 2.0 + vertical {
      // 地图左侧的外侧
      cx = -pad
      cy = pick - horizontal * 2.0
    } else {
      // 地图右侧的外侧
      cx = field_w + pad
      cy = pick - horizontal * 2.0 - vertical
    }
    let dx = cx - self.player.x
    let dy = cy - self.player.y
    if dx * dx + dy * dy >= min_dist_sq {
      x = cx
      y = cy
      placed = true
    }
    tries = tries + 1
  }
  if !placed {
    // 最终兜底：在四个外侧角落中选择离玩家最远的位置
    let xs : Array[Double] = [-pad, field_w + pad, -pad, field_w + pad]
    let ys : Array[Double] = [-pad, -pad, field_h + pad, field_h + pad]
    let mut best_sq = -1.0
    for i = 0; i < 4; i = i + 1 {
      let dx = xs[i] - self.player.x
      let dy = ys[i] - self.player.y
      let sq = dx * dx + dy * dy
      if sq > best_sq {
        best_sq = sq
        x = xs[i]
        y = ys[i]
      }
    }
  }
  match kind {
    Slime => self.enemies.push(Enemy::new(x, y, hp, slime_speed))
    BigSlime => self.enemies.push(Enemy::new_big(x, y, hp))
    GreenSlime => self.enemies.push(Enemy::new_green_slime(x, y, hp))
    BlueSlime => self.enemies.push(Enemy::new_blue_slime(x, y, hp))
    GoldenSlime => {
      let e = Enemy::new_golden(x, y, hp)
      e.entering_map = true
      self.enemies.push(e)
    }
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
      let inside_map = e.x >= 0.0 &&
        e.x <= field_w &&
        e.y >= 0.0 &&
        e.y <= field_h
      if inside_map && e.shoot_cooldown <= 0.0 {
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
      if e.entering_map {
        // 从地图外先走向地图中心，真正进入地图内部后再开始随机漫步
        let cx = field_w / 2.0
        let cy = field_h / 2.0
        let dx = cx - e.x
        let dy = cy - e.y
        let len = (dx * dx + dy * dy).sqrt()
        if len > 0.0001 {
          e.x = e.x + dx / len * e.speed * dt
          e.y = e.y + dy / len * e.speed * dt
        }
        if e.x >= e.radius &&
          e.x <= field_w - e.radius &&
          e.y >= e.radius &&
          e.y <= field_h - e.radius {
          e.entering_map = false
          e.wander_timer = 0.0
        }
      } else {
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
      if in_map(e.x, e.y) && hits(b.x, b.y, b.radius, e.x, e.y, e.radius) {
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
      if o.golden {
        self.grant_reward()
        return
      }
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
  // 满血复活：2% 概率进入本轮候选的特殊技能
  if self.rng.below(100) < 2 {
    specials.push(Upgrade::Revive)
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
  if e.kind is GoldenSlime {
    self.orbs.push(Orb::new_golden(e.x, e.y))
  } else if e.exp_value > 0 {
    let orb = if e.kind is SilverSlime {
      Orb::new_silver(e.x, e.y, e.exp_value)
    } else {
      Orb::new(e.x, e.y, e.exp_value)
    }
    self.orbs.push(orb)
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
  if p.hp < p.max_hp {
    pool.push(Upgrade::Revive)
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
