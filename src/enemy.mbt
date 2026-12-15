///|
/// 红色史莱姆。只有一种敌人，行为就三条：追人、撞人、会死。
priv struct Enemy {
  mut x : Double
  mut y : Double
  mut hp : Double
  speed : Double
  damage : Double
  mut touch_cooldown : Double
  exp_value : Int32
  radius : Double
}

///|
fn Enemy::new(x : Double, y : Double, hp : Double, speed : Double) -> Enemy {
  {
    x,
    y,
    hp,
    speed,
    damage: 10.0,
    touch_cooldown: 0.0,
    exp_value: 5,
    radius: 12.0,
  }
}

///|
/// 朝玩家移动。撞到玩家就扣血，但每次伤害后要等冷却，
/// 否则贴脸站着会被瞬间抽干。
fn Enemy::update(self : Enemy, dt : Double, player : Player) -> Unit {
  let dx = player.x - self.x
  let dy = player.y - self.y
  let len = (dx * dx + dy * dy).sqrt()
  let touch = self.radius + player.radius
  if self.touch_cooldown > 0.0 {
    self.touch_cooldown = self.touch_cooldown - dt
  }
  if len > 0.0001 {
    // 只有在还没贴上时才往前走，避免在玩家身上抖动
    if len > touch {
      self.x = self.x + dx / len * self.speed * dt
      self.y = self.y + dy / len * self.speed * dt
    }
  }
  if len <= touch && self.touch_cooldown <= 0.0 && player.invuln <= 0.0 {
    player.take_damage(self.damage)
    self.touch_cooldown = 0.8
  }
}

///|
/// 子弹打死敌人时调用：返回掉落的经验值。
fn Enemy::take_damage(self : Enemy, amount : Double) -> Bool {
  self.hp = self.hp - amount
  self.hp <= 0.0
}
