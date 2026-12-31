///|
/// ===== 第二阶段：多导出两组"给 JS 画的坐标" =====
#export_name("reset")
pub fn reset(seed : Int32) -> Unit {
  game.reset(seed)
}

///|
#export_name("step")
pub fn step(
  dt : Double,
  up : Bool,
  down : Bool,
  left : Bool,
  right : Bool,
) -> Unit {
  game.step(dt, up, down, left, right)
}

///|
/// [x, y, hp, max_hp, level, exp, exp_need, elapsed, kills, damage, interval]
#export_name("player_state")
pub fn player_state() -> Array[Double] {
  let p = game.player
  [
    p.x,
    p.y,
    p.hp,
    p.max_hp,
    p.level.to_double(),
    p.exp.to_double(),
    p.exp_need.to_double(),
    game.elapsed,
    game.kills.to_double(),
    p.damage,
    p.interval,
  ]
}

///|
/// 每个敌人 4 个数：x, y, 半径, 种类（0 普通，1 大，2 绿色，3 蓝色，4 金色，5 银色）
#export_name("enemy_data")
pub fn enemy_data() -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < game.enemies.length(); i = i + 1 {
    let e = game.enemies[i]
    out.push(e.x)
    out.push(e.y)
    out.push(e.radius)
    out.push(e.kind_id().to_double())
  }
  out
}

///|
/// 每个敌人的受击泛白标记：1.0 表示当前应全白渲染，0.0 表示正常显示。
#export_name("enemy_flash_data")
pub fn enemy_flash_data() -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < game.enemies.length(); i = i + 1 {
    out.push(if game.enemies[i].hit_flash > 0.0 { 1.0 } else { 0.0 })
  }
  out
}

///|
/// 每个子弹 2 个数：x, y
#export_name("bullet_data")
pub fn bullet_data() -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < game.bullets.length(); i = i + 1 {
    out.push(game.bullets[i].x)
    out.push(game.bullets[i].y)
  }
  out
}

///|
/// 旋转弹位置：未获得技能时返回空数组，否则每个旋转弹 2 个数 [x, y]。
#export_name("spin_bullet_data")
pub fn spin_bullet_data() -> Array[Double] {
  let out : Array[Double] = []
  let p = game.player
  let count = p.spin_level
  if count > 0 {
    let radius = p.spin_radius()
    let step_angle = 6.283185307179586 / count.to_double()
    for k = 0; k < count; k = k + 1 {
      let angle = p.spin_angle + step_angle * k.to_double()
      out.push(p.x + @math.cos(angle) * radius)
      out.push(p.y + @math.sin(angle) * radius)
    }
  }
  out
}

///|
/// ===== 第三阶段：经验球与升级三选一 =====
#export_name("orb_data")
pub fn orb_data() -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < game.orbs.length(); i = i + 1 {
    out.push(game.orbs[i].x)
    out.push(game.orbs[i].y)
    let kind = if game.orbs[i].golden {
      2.0
    } else if game.orbs[i].silver {
      1.0
    } else {
      0.0
    }
    out.push(kind)
  }
  out
}

///|
#export_name("is_level_up")
pub fn is_level_up() -> Bool {
  game.is_level_up
}

///|
/// 当前三个选项的编号，顺序随机。
#export_name("upgrade_choices")
pub fn upgrade_choices() -> Array[Int32] {
  let out : Array[Int32] = []
  for i = 0; i < game.choices.length(); i = i + 1 {
    out.push(
      match game.choices[i] {
        AttackUp => 0
        HpUp => 1
        HasteUp => 2
        TripleShot => 3
        ScatterShot => 4
        SpinShot => 5
        DamageProtection => 6
        MaxHpUp => 7
        Revive => 8
      },
    )
  }
  out
}

///|
#export_name("choose_upgrade")
pub fn choose_upgrade(idx : Int32) -> Unit {
  game.choose(idx)
}

///|
/// 选项文案交给 JS 显示，但文字留在 MoonBit 里，
/// 这样以后加第四种强化只改一个地方。
#export_name("upgrade_text")
pub fn upgrade_text(id : Int32) -> String {
  Upgrade::from_int(id).name(game.player)
}

///|
/// ===== 第四阶段：死亡与结算 =====
#export_name("is_game_over")
pub fn is_game_over() -> Bool {
  game.is_game_over
}

///|
/// 伤害保护护盾是否正在生效。
#export_name("is_protected")
pub fn is_protected() -> Bool {
  game.player.protection_left > 0.0
}

///|
/// 每个敌方弹幕 2 个数：x, y。
#export_name("enemy_bullet_data")
pub fn enemy_bullet_data() -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < game.enemy_bullets.length(); i = i + 1 {
    out.push(game.enemy_bullets[i].x)
    out.push(game.enemy_bullets[i].y)
  }
  out
}

///|
/// 是否有待领取的金色史莱姆技能奖励。
#export_name("has_reward")
pub fn has_reward() -> Bool {
  game.has_reward
}

///|
/// 待领取奖励的文案。
#export_name("reward_text")
pub fn reward_text() -> String {
  game.reward_text
}

///|
/// 接受当前的金色史莱姆技能奖励并应用。
#export_name("accept_reward")
pub fn accept_reward() -> Unit {
  game.accept_reward()
}

///|
/// 拒绝当前的金色史莱姆技能奖励。
#export_name("reject_reward")
pub fn reject_reward() -> Unit {
  game.reject_reward()
}

///|
/// 旧接口：清除奖励状态但不应用奖励（等同拒绝）。
#export_name("clear_reward")
pub fn clear_reward() -> Unit {
  game.reject_reward()
}

///|
/// 设置鼠标瞄准：active=true 时玩家朝鼠标方向自动射击，否则维持自动锁定敌人。
#export_name("set_mouse_aim")
pub fn set_mouse_aim(x : Double, y : Double, active : Bool) -> Unit {
  game.aim_active = active
  if active {
    game.aim_x = x
    game.aim_y = y
  }
}
