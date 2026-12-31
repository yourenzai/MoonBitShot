///|
/// 普通史莱姆基础移速，其他敌人按此派生。
let slime_speed : Double = 39.0

///|
/// 普通史莱姆的基础碰撞半径（贴近贴图体型）。
let slime_radius : Double = 15.0

///|
/// 蓝色史莱姆的停步攻击距离。
let blue_stop_range : Double = 150.0

///|
/// 蓝色史莱姆的开火间隔与弹幕速度。
let blue_fire_interval : Double = 4.0

///|
let blue_bullet_speed : Double = 115.0

///|
/// 金色史莱姆的碰撞半径（奖励怪）。
let golden_radius : Double = 36.0

///|
/// 敌人受击后的全白闪烁持续时间（秒）。
let enemy_hit_flash_time : Double = 0.1

///|
/// 敌人类型：普通史莱姆、大史莱姆、绿色史莱姆、蓝色史莱姆、金色史莱姆和银色史莱姆。
priv enum EnemyKind {
  Slime
  BigSlime
  GreenSlime
  BlueSlime
  GoldenSlime
  SilverSlime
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
  mut shoot_cooldown : Double
  mut wander_timer : Double
  mut wander_dx : Double
  mut wander_dy : Double
  mut entering_map : Bool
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
    shoot_cooldown: 0.0,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
    hit_flash: 0.0,
    exp_value: 5,
    radius: slime_radius,
    kind: Slime,
  }
}

///|
/// 大史莱姆：红色正方形外观，半径 45，移速 19.5（普通史莱姆的一半），血量/经验均为 2 倍，接触伤害与普通史莱姆相同为 1。
fn Enemy::new_big(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp: hp * 2.0,
    speed: slime_speed / 2.0,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    shoot_cooldown: 0.0,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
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
    shoot_cooldown: 0.0,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
    hit_flash: 0.0,
    exp_value: 5,
    radius: slime_radius,
    kind: GreenSlime,
  }
}

///|
/// 蓝色史莱姆：红色史莱姆的变种，移速为普通史莱姆的一半，进入射程后停下发射弹幕。
/// 血量、伤害和经验与普通史莱姆相同。
fn Enemy::new_blue_slime(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp,
    speed: slime_speed / 2.0,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    shoot_cooldown: 1.2,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
    hit_flash: 0.0,
    exp_value: 5,
    radius: slime_radius,
    kind: BlueSlime,
  }
}

///|
/// 金色史莱姆：奖励怪，血量为大史莱姆的 3 倍（普通史莱姆的 6 倍），击杀后掉落金色小球，拾取后随机获得技能。
fn Enemy::new_golden(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp: hp * 6.0,
    speed: slime_speed * 2.0,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    shoot_cooldown: 0.0,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
    hit_flash: 0.0,
    exp_value: 0,
    radius: golden_radius,
    kind: GoldenSlime,
  }
}

///|
/// 银色史莱姆：奖励怪，血量是普通史莱姆的 3 倍，移速与普通史莱姆相同，会正常追击并攻击玩家；
/// 击杀后掉落大量经验（单个经验球 50 点）。
fn Enemy::new_silver(x : Double, y : Double, hp : Double) -> Enemy {
  {
    x,
    y,
    hp: hp * 3.0,
    speed: slime_speed,
    damage: 1.0,
    touch_cooldown: 0.0,
    spin_cooldown: 0.0,
    shoot_cooldown: 0.0,
    wander_timer: 0.0,
    wander_dx: 1.0,
    wander_dy: 0.0,
    entering_map: false,
    hit_flash: 0.0,
    exp_value: 50,
    radius: slime_radius,
    kind: SilverSlime,
  }
}

///|
/// 0 普通史莱姆，1 大史莱姆，2 绿色史莱姆，3 蓝色史莱姆，4 金色史莱姆，5 银色史莱姆。
fn Enemy::kind_id(self : Enemy) -> Int32 {
  match self.kind {
    Slime => 0
    BigSlime => 1
    GreenSlime => 2
    BlueSlime => 3
    GoldenSlime => 4
    SilverSlime => 5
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
    // 蓝色史莱姆进入射程后停下远程攻击；金色史莱姆不追击，移动由随机漫步控制
    if self.kind is BlueSlime {
      let outside = self.x < self.radius ||
        self.x > field_w - self.radius ||
        self.y < self.radius ||
        self.y > field_h - self.radius
      if len > blue_stop_range || outside {
        self.x = self.x + dx / len * self.speed * dt
        self.y = self.y + dy / len * self.speed * dt
      }
    } else if self.kind is GoldenSlime {
      ()
    } else if len > touch {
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
