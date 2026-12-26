///|
/// 普通史莱姆基础移速，其他敌人按此派生。
let slime_speed : Double = 39.0

///|
/// 普通史莱姆的基础碰撞半径（贴近贴图体型）。
let slime_radius : Double = 15.0

///|
/// 敌人受击后的全白闪烁持续时间（秒）。
let enemy_hit_flash_time : Double = 0.1

///|
/// 敌人类型：普通史莱姆、大史莱姆和绿色史莱姆。
priv enum EnemyKind {
  Slime
  BigSlime
  GreenSlime
}

///|
/// 敌人。行为就三条：追人、撞人、会死。
/// 大史莱姆体型为普通史莱姆的 3 倍、移速为一半、血量为 2 倍。
priv struct Enemy {
  mut x : Double
  mut y : Double
  mut hp : Double
  speed : Double
  damage : Double
  mut touch_cooldown : Double
  mut spin_cooldown : Double
  mut hit_flash : Double
  exp_value : Int32
  radius : Double
  kind : EnemyKind
}

///|
fn Enemy::new(x : Double, y : Double, hp : Double, speed : Double) -> Enemy {
  {
    x,
    y,
    hp,
    speed,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    hit_flash: 0.0,
    exp_value: 5,
    radius: slime_radius,
    kind: Slime,
  }
}

///|
/// 大史莱姆：红色正方形外观，半径 45，移速 19.5（普通史莱姆的一半），血量/伤害/经验均为 2 倍。
fn Enemy::new_big(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp: hp * 2.0,
    speed: slime_speed / 2.0,
    damage: 1.0 * 2.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    hit_flash: 0.0,
    exp_value: 5 * 2,
    radius: slime_radius * 3.0,
    kind: BigSlime,
  }
}

///|
/// 绿色史莱姆：绿色三角形外观，移速为普通史莱姆的 2 倍，血量减半，伤害和经验不变。
fn Enemy::new_green_slime(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp: hp / 2.0,
    speed: slime_speed * 2.0,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    hit_flash: 0.0,
    exp_value: 5,
    radius: slime_radius,
    kind: GreenSlime,
  }
}

///|
/// 0 表示普通史莱姆，1 表示大史莱姆，2 表示绿色史莱姆，供 JS 选择绘制形状。
fn Enemy::kind_id(self : Enemy) -> Int32 {
  match self.kind {
    Slime => 0
    BigSlime => 1
    GreenSlime => 2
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
  if self.spin_cooldown > 0.0 {
    self.spin_cooldown = self.spin_cooldown - dt
  }
  if self.hit_flash > 0.0 {
    self.hit_flash = self.hit_flash - dt
    if self.hit_flash < 0.0 {
      self.hit_flash = 0.0
    }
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
  self.hit_flash = enemy_hit_flash_time
  self.hp = self.hp - amount
  self.hp <= 0.0
}
