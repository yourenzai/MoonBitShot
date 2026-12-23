///|
/// 自动攻击：找范围内最近的敌人，朝它发射子弹。
/// 获得三连发后三颗子弹从玩家身体依次射出、沿直线排列；
/// 获得散弹后每次攻击发射五颗扇形子弹，攻击间隔不变。
fn Game::update_weapon(self : Game, dt : Double) -> Unit {
  let p = self.player
  p.cooldown = p.cooldown - dt
  if p.cooldown > 0.0 {
    return
  }
  let mut best = -1
  let mut best_sq = p.range * p.range
  for i = 0; i < self.enemies.length(); i = i + 1 {
    let e = self.enemies[i]
    let dx = e.x - p.x
    let dy = e.y - p.y
    let sq = dx * dx + dy * dy
    if sq < best_sq {
      best_sq = sq
      best = i
    }
  }
  if best < 0 {
    return
  }
  let e = self.enemies[best]
  let dx = e.x - p.x
  let dy = e.y - p.y
  let len = (dx * dx + dy * dy).sqrt()
  if len < 0.0001 {
    return
  }
  let speed = 200.0
  if p.scatter_shot {
    let ux = dx / len
    let uy = dy / len
    let step_angle = 0.18
    for i = -2; i <= 2; i = i + 1 {
      let angle = step_angle * i.to_double()
      let c = @math.cos(angle)
      let s = @math.sin(angle)
      let vx = (ux * c - uy * s) * speed
      let vy = (ux * s + uy * c) * speed
      self.bullets.push(Projectile::new(p.x, p.y, vx, vy, p.damage))
    }
  } else if p.triple_shot {
    let ux = dx / len
    let uy = dy / len
    let vx = ux * speed
    let vy = uy * speed
    let gap = 40.0
    // 三颗都从玩家身体中心射出；后两颗按“间距 / 弹速”的延迟依次生成，
    // 这样它们在同一条直线上保持 40 像素间隔，又不会从玩家身后冒出来。
    let delay = gap / speed
    self.bullets.push(Projectile::new(p.x, p.y, vx, vy, p.damage))
    self.pending_bullets.push({ delay, vx, vy, damage: p.damage, })
    self.pending_bullets.push({ delay: delay * 2.0, vx, vy, damage: p.damage, })
  } else {
    self.bullets.push(
      Projectile::new(p.x, p.y, dx / len * speed, dy / len * speed, p.damage),
    )
  }
  p.cooldown = p.interval
}

///|
/// 三连发中尚未射出的后续子弹。延迟结束后从玩家当前位置生成。
priv struct PendingBullet {
  mut delay : Double
  vx : Double
  vy : Double
  damage : Double
}

///|
fn Game::update_pending_bullets(self : Game, dt : Double) -> Unit {
  let p = self.player
  let mut i = self.pending_bullets.length() - 1
  while i >= 0 {
    let b = self.pending_bullets[i]
    b.delay = b.delay - dt
    if b.delay <= 0.0 {
      self.bullets.push(Projectile::new(p.x, p.y, b.vx, b.vy, b.damage))
      ignore(self.pending_bullets.remove(i))
    }
    i = i - 1
  }
}
