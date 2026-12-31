///|
/// 旋转弹 Lv1 的基础轨道半径（像素）。
let spin_base_radius : Double = 41.0

///|
/// 旋转弹 Lv1 的基础角速度（弧度/秒）。
let spin_base_omega : Double = 4.0

///|
/// 旋转弹的碰撞半径。
let spin_bullet_radius : Double = 5.0

///|
/// 旋转弹对同一个敌人的受击冷却。
let spin_hit_cooldown : Double = 0.5

///|
/// 自动攻击：鼠标在页面内时朝鼠标方向射击，鼠标离开页面时自动锁定范围内最近的敌人。
/// 获得三连发后三颗子弹从玩家身体依次射出、沿直线排列；
/// 获得散弹后每次攻击发射五颗扇形子弹，攻击间隔不变。
fn Game::update_weapon(self : Game, dt : Double) -> Unit {
  let p = self.player
  p.cooldown = p.cooldown - dt
  if p.cooldown > 0.0 {
    return
  }
  let mut dx = 0.0
  let mut dy = 0.0
  if self.aim_active {
    dx = self.aim_x - p.x
    dy = self.aim_y - p.y
  } else {
    let mut best = -1
    let mut best_sq = p.range * p.range
    for i = 0; i < self.enemies.length(); i = i + 1 {
      let e = self.enemies[i]
      if in_map(e.x, e.y) {
        let ex = e.x - p.x
        let ey = e.y - p.y
        let sq = ex * ex + ey * ey
        if sq < best_sq {
          best_sq = sq
          best = i
        }
      }
    }
    if best < 0 {
      return
    }
    let e = self.enemies[best]
    dx = e.x - p.x
    dy = e.y - p.y
  }
  let len = (dx * dx + dy * dy).sqrt()
  if len < 0.0001 {
    return
  }
  let speed = 300.0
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

///|
/// 旋转弹：子弹数量等于技能等级（Lv1 1 颗、Lv2 2 颗、Lv3 3 颗），
/// 均匀分布在轨道上围绕玩家旋转，碰到敌人时造成伤害。
/// 每个敌人有短暂受击冷却，避免贴着脸时每帧都掉血。
fn Game::update_spin(self : Game, dt : Double) -> Unit {
  let p = self.player
  let count = p.spin_level
  if count <= 0 {
    return
  }
  p.spin_angle = p.spin_angle + p.spin_omega() * dt
  let radius = p.spin_radius()
  let damage = p.spin_damage()
  let step_angle = 6.283185307179586 / count.to_double()
  let mut i = self.enemies.length() - 1
  while i >= 0 {
    let e = self.enemies[i]
    if e.spin_cooldown <= 0.0 && in_map(e.x, e.y) {
      let mut hit = false
      for k = 0; k < count; k = k + 1 {
        let angle = p.spin_angle + step_angle * k.to_double()
        let bx = p.x + @math.cos(angle) * radius
        let by = p.y + @math.sin(angle) * radius
        if hits(bx, by, spin_bullet_radius, e.x, e.y, e.radius) {
          hit = true
        }
      }
      if hit {
        e.spin_cooldown = spin_hit_cooldown
        if e.take_damage(damage) {
          self.kill_enemy(i)
        }
      }
    }
    i = i - 1
  }
}
