///|
/// 自动攻击：找范围内最近的敌人，朝它发射子弹。
/// 获得三连发后每次攻击沿直线发射三颗子弹；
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
  let speed = 420.0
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
    let gap = 12.0
    self.bullets.push(
      Projectile::new(
        p.x - ux * gap * 2.0,
        p.y - uy * gap * 2.0,
        vx,
        vy,
        p.damage,
      ),
    )
    self.bullets.push(
      Projectile::new(p.x - ux * gap, p.y - uy * gap, vx, vy, p.damage),
    )
    self.bullets.push(Projectile::new(p.x, p.y, vx, vy, p.damage))
  } else {
    self.bullets.push(
      Projectile::new(p.x, p.y, dx / len * speed, dy / len * speed, p.damage),
    )
  }
  p.cooldown = p.interval
}
