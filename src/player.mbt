///|
/// 玩家。
priv struct Player {
  mut x : Double
  mut y : Double
  mut hp : Double
  mut invuln : Double
  mut max_hp : Double
  speed : Double
  mut damage : Double
  mut interval : Double
  mut cooldown : Double
  range : Double
  mut level : Int32
  mut exp : Int32
  mut exp_need : Int32
  mut triple_shot : Bool
  mut heal_on_kill : Bool
  mut attack_level : Int32
  mut haste_level : Int32
  mut max_hp_level : Int32
  mut scatter_shot : Bool
  mut spin_level : Int32
  mut spin_angle : Double
  mut damage_protection : Bool
  mut protection_left : Double
  radius : Double
}

///|
fn Player::new(x : Double, y : Double) -> Player {
  {
    x,
    y,
    hp: 5.0,
    invuln: 0.0,
    max_hp: 5.0,
    speed: 180.0,
    damage: 10.0,
    interval: 1.0,
    cooldown: 1.0,
    range: 375.0,
    level: 1,
    exp: 0,
    exp_need: 20,
    triple_shot: false,
    heal_on_kill: false,
    attack_level: 0,
    haste_level: 0,
    max_hp_level: 0,
    scatter_shot: false,
    spin_level: 0,
    spin_angle: 0.0,
    damage_protection: false,
    protection_left: 0.0,
    radius: 18.0,
  }
}

///|
fn Player::update(
  self : Player,
  dt : Double,
  up : Bool,
  down : Bool,
  left : Bool,
  right : Bool,
) -> Unit {
  let mut dx = 0.0
  let mut dy = 0.0
  if up {
    dy = dy - 1.0
  }
  if down {
    dy = dy + 1.0
  }
  if left {
    dx = dx - 1.0
  }
  if right {
    dx = dx + 1.0
  }
  // 斜着走不能比直走快：先把方向归一化成长度 1
  let len = (dx * dx + dy * dy).sqrt()
  if len > 0.0 {
    dx = dx / len
    dy = dy / len
  }
  if self.invuln > 0.0 {
    self.invuln = self.invuln - dt
  }
  if self.protection_left > 0.0 {
    self.protection_left = self.protection_left - dt
    if self.protection_left < 0.0 {
      self.protection_left = 0.0
    }
  }
  self.x = self.x + dx * self.speed * dt
  self.y = self.y + dy * self.speed * dt
  self.clamp_to_map()
}

///|
fn Player::clamp_to_map(self : Player) -> Unit {
  let m = self.radius
  if self.x < m {
    self.x = m
  }
  if self.x > field_w - m {
    self.x = field_w - m
  }
  if self.y < m {
    self.y = m
  }
  if self.y > field_h - m {
    self.y = field_h - m
  }
}

///|
fn Player::take_damage(self : Player, amount : Double) -> Unit {
  // 无敌帧：刚被撞过就不吃第二次伤害，否则一群敌人贴脸是瞬间秒杀
  if self.invuln > 0.0 {
    return
  }
  // 伤害保护：技能触发期间完全免疫伤害
  if self.protection_left > 0.0 {
    return
  }
  self.invuln = 0.6
  self.hp = self.hp - amount
  if self.hp < 0.0 {
    self.hp = 0.0
  }
}

///|
fn Player::heal(self : Player, amount : Double) -> Unit {
  self.hp = self.hp + amount
  if self.hp > self.max_hp {
    self.hp = self.max_hp
  }
}

///|
/// 吃经验，返回本次提升的等级数；溢出经验会连续结算多级。
fn Player::gain_exp(self : Player, amount : Int32) -> Int32 {
  self.exp = self.exp + amount
  let mut levels = 0
  while self.exp >= self.exp_need {
    self.exp = self.exp - self.exp_need
    self.level = self.level + 1
    self.exp_need = self.exp_need * 2
    levels = levels + 1
  }
  levels
}

///|
/// 旋转弹伤害：Lv1 为攻击力的 50%，之后每级提高到 60%、70%。
fn Player::spin_damage(self : Player) -> Double {
  if self.spin_level <= 0 {
    0.0
  } else {
    self.damage * (0.5 + 0.1 * (self.spin_level - 1).to_double())
  }
}

///|
/// 旋转弹当前轨道半径：Lv1 基础 41px，每升一级提升 10%。
fn Player::spin_radius(self : Player) -> Double {
  if self.spin_level <= 0 {
    0.0
  } else {
    spin_base_radius * (1.0 + 0.1 * (self.spin_level - 1).to_double())
  }
}

///|
/// 旋转弹当前角速度：Lv1 基础 4.0 rad/s，每升一级提升 10%。
fn Player::spin_omega(self : Player) -> Double {
  if self.spin_level <= 0 {
    0.0
  } else {
    spin_base_omega * (1.0 + 0.1 * (self.spin_level - 1).to_double())
  }
}
