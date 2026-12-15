///|
/// 自动攻击：找范围内最近的敌人，朝它发射一颗子弹。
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
  self.bullets.push(
    Projectile::new(p.x, p.y, dx / len * speed, dy / len * speed, p.damage),
  )
  p.cooldown = p.interval
}
