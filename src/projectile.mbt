///|
/// 子弹。第一版只有一种：直着飞、打一个、有寿命。
priv struct Projectile {
  mut x : Double
  mut y : Double
  vx : Double
  vy : Double
  damage : Double
  mut life : Double
  radius : Double
}

///|
fn Projectile::new(
  x : Double,
  y : Double,
  vx : Double,
  vy : Double,
  damage : Double,
) -> Projectile {
  { x, y, vx, vy, damage, life: 2.0, radius: 4.0, }
}

///|
fn Projectile::update(self : Projectile, dt : Double) -> Unit {
  self.x = self.x + self.vx * dt
  self.y = self.y + self.vy * dt
  self.life = self.life - dt
}

///|
/// 出界或者寿命用完就该删掉。
fn Projectile::is_dead(self : Projectile) -> Bool {
  self.life <= 0.0 ||
  self.x < -20.0 ||
  self.y < -20.0 ||
  self.x > field_w + 20.0 ||
  self.y > field_h + 20.0
}

///|
/// 圆和圆是否相交：比较平方距离，不开方，省一次 sqrt。
fn hits(
  a_x : Double,
  a_y : Double,
  a_r : Double,
  b_x : Double,
  b_y : Double,
  b_r : Double,
) -> Bool {
  let dx = a_x - b_x
  let dy = a_y - b_y
  let r = a_r + b_r
  dx * dx + dy * dy <= r * r
}

///|
/// 敌方远程弹幕（蓝色史莱姆使用）。
priv struct EnemyBullet {
  mut x : Double
  mut y : Double
  vx : Double
  vy : Double
  damage : Double
  mut life : Double
  radius : Double
}

///|
fn EnemyBullet::new(
  x : Double,
  y : Double,
  vx : Double,
  vy : Double,
  damage : Double,
) -> EnemyBullet {
  { x, y, vx, vy, damage, life: 4.0, radius: 5.0, }
}

///|
fn EnemyBullet::update(self : EnemyBullet, dt : Double) -> Unit {
  self.x = self.x + self.vx * dt
  self.y = self.y + self.vy * dt
  self.life = self.life - dt
}

///|
fn EnemyBullet::is_dead(self : EnemyBullet) -> Bool {
  self.life <= 0.0 ||
  self.x < -30.0 ||
  self.y < -30.0 ||
  self.x > field_w + 30.0 ||
  self.y > field_h + 30.0
}
