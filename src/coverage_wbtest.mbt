///|
fn close_to(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
test "rng edge cases" {
  let r = Rng::new(1)
  assert_eq(r.below(0), 0)
  assert_eq(r.below(-10), 0)
  let r2 = Rng::new(123)
  r2.state = 0
  assert_eq(r2.next_int(), 1)
  let r0 = Rng::new(0)
  let r1 = Rng::new(1)
  assert_eq(r0.next_int(), r1.next_int())
}

///|
test "player protection decay clamp and spin zero level" {
  let p = Player::new(0.0, 0.0)
  assert_eq(p.spin_damage(), 0.0)
  assert_eq(p.spin_radius(), 0.0)
  assert_eq(p.spin_omega(), 0.0)
  // 护盾剩余时间衰减到 0 以下时夹紧为 0
  p.protection_left = 0.05
  p.update(0.1, false, false, false, false)
  assert_eq(p.protection_left, 0.0)
  // 护盾生效时免伤，归零后恢复受伤
  p.protection_left = 1.0
  p.invuln = 0.0
  p.take_damage(1.0)
  assert_eq(p.hp, 5.0)
  p.protection_left = 0.0
  p.invuln = 0.0
  p.take_damage(1.0)
  assert_eq(p.hp, 4.0)
}

///|
test "spawn enemies covers all special kinds and stays inside bounds" {
  let seen : Array[Bool] = [false, false, false, false, false, false]
  let g = Game::new()
  for seed = 1; seed <= 1200; seed = seed + 1 {
    g.reset(seed)
    g.spawn_enemies(0.0)
    for i = 0; i < g.enemies.length(); i = i + 1 {
      let k = g.enemies[i].kind_id()
      if k >= 0 && k < 6 {
        seen[k] = true
      }
    }
  }
  for k = 0; k < 6; k = k + 1 {
    assert_true(seen[k])
  }
  // 玩家远在地图外时，所有种类仍应生成在地图外侧边缘
  g.reset(1)
  g.player.x = field_w + 1000.0
  g.player.y = field_h + 1000.0
  let kinds : Array[EnemyKind] = [
    Slime,
    BigSlime,
    GreenSlime,
    BlueSlime,
    GoldenSlime,
    SilverSlime,
  ]
  for kind in kinds {
    g.spawn_enemy_at_edge(kind, 20.0)
  }
  assert_eq(g.enemies.length(), 6)
  for i = 0; i < g.enemies.length(); i = i + 1 {
    let e = g.enemies[i]
    let pad = e.radius + 20.0
    let on_top = (e.y + pad).abs() < 0.000001 && e.x >= 0.0 && e.x <= field_w
    let on_bottom = (e.y - (field_h + pad)).abs() < 0.000001 &&
      e.x >= 0.0 &&
      e.x <= field_w
    let on_left = (e.x + pad).abs() < 0.000001 && e.y >= 0.0 && e.y <= field_h
    let on_right = (e.x - (field_w + pad)).abs() < 0.000001 &&
      e.y >= 0.0 &&
      e.y <= field_h
    assert_true(on_top || on_bottom || on_left || on_right)
    assert_true(e.x < 0.0 || e.x > field_w || e.y < 0.0 || e.y > field_h)
  }
}

///|
test "golden slime bounces off walls and clamps inside map" {
  let g = Game::new()
  // 右下溢出：反弹后仍越界，最终夹回右下边界内
  g.reset(1)
  g.enemies.push(Enemy::new_golden(field_w, field_h, 20.0))
  let e = g.enemies[0]
  e.wander_timer = 100.0
  e.wander_dx = 1.0
  e.wander_dy = 1.0
  g.update_enemies(0.1)
  assert_eq(e.x, field_w - golden_radius)
  assert_eq(e.y, field_h - golden_radius)
  assert_true(e.wander_dx < 0.0)
  assert_true(e.wander_dy < 0.0)
  // 左上溢出：反弹后夹回左上边界内
  g.reset(1)
  g.enemies.push(Enemy::new_golden(0.0, 0.0, 20.0))
  let e2 = g.enemies[0]
  e2.wander_timer = 100.0
  e2.wander_dx = 1.0
  e2.wander_dy = 1.0
  g.update_enemies(0.1)
  assert_eq(e2.x, golden_radius)
  assert_eq(e2.y, golden_radius)
  assert_true(e2.wander_dx < 0.0)
  assert_true(e2.wander_dy < 0.0)
}

///|
test "experience orb pulls toward player before pickup" {
  let g = Game::new()
  let start_x = g.player.x + 100.0
  g.orbs.push(Orb::new(start_x, g.player.y, 4))
  g.update_orbs(0.1)
  assert_eq(g.orbs.length(), 1)
  assert_true(close_to(g.orbs[0].x, start_x - 26.0, 0.000001))
  assert_true(close_to(g.orbs[0].y, g.player.y, 0.000001))
  // 距离小于单帧拉力时不移动，但进入拾取范围后被吸收
  g.orbs[0].x = g.player.x + 20.0
  g.update_orbs(0.1)
  assert_eq(g.orbs.length(), 0)
  assert_eq(g.player.exp, 4)
}

///|
test "roll choices can draw triple shot and scatter shot candidates" {
  let g = Game::new()
  let mut saw_triple = false
  let mut saw_scatter = false
  for seed = 1; seed <= 500; seed = seed + 1 {
    g.reset(seed)
    g.roll_choices()
    for i = 0; i < g.choices.length(); i = i + 1 {
      if g.choices[i] is TripleShot {
        saw_triple = true
      }
      if g.choices[i] is ScatterShot {
        saw_scatter = true
      }
    }
    if saw_triple && saw_scatter {
      break
    }
  }
  assert_true(saw_triple)
  assert_true(saw_scatter)
}

///|
test "choose ignores invalid state and out of range indices" {
  let g = Game::new()
  g.is_level_up = false
  g.choices.push(Upgrade::AttackUp)
  g.choose(0)
  assert_eq(g.choices.length(), 1)
  assert_false(g.is_level_up)
  g.is_level_up = true
  g.choices.clear()
  g.choices.push(Upgrade::AttackUp)
  g.choices.push(Upgrade::HasteUp)
  g.choices.push(Upgrade::HpUp)
  g.choose(-1)
  g.choose(3)
  assert_eq(g.choices.length(), 3)
  assert_true(g.is_level_up)
  assert_eq(g.player.attack_level, 0)
  g.choose(0)
  assert_eq(g.player.attack_level, 1)
  assert_eq(g.player.damage, 15.0)
  assert_eq(g.choices.length(), 0)
  assert_false(g.is_level_up)
}

///|
test "grant reward reports all upgrades maxed" {
  let g = Game::new()
  let p = g.player
  p.attack_level = 3
  p.heal_on_kill = true
  p.haste_level = 3
  p.spin_level = 3
  p.damage_protection = true
  p.max_hp_level = 5
  p.triple_shot = true
  p.scatter_shot = true
  g.grant_reward()
  assert_true(g.has_reward)
  assert_eq(g.reward_text, "强化已全部满级")
}

///|
test "weapon does not fire when mouse is on player" {
  let g = Game::new()
  g.player.cooldown = 0.0
  g.aim_active = true
  g.aim_x = g.player.x
  g.aim_y = g.player.y
  g.update_weapon(0.0)
  assert_eq(g.bullets.length(), 0)
}

///|
test "exported api positive state branches" {
  game.reset(777)
  // spin_bullet_data 在已解锁时返回对应数量的坐标
  game.player.spin_level = 2
  game.player.spin_angle = 0.0
  let pts = spin_bullet_data()
  assert_eq(pts.length(), 4)
  let radius = game.player.spin_radius()
  assert_true(close_to(pts[0], game.player.x + radius, 0.000001))
  assert_true(close_to(pts[1], game.player.y, 0.000001))
  assert_true(close_to(pts[2], game.player.x - radius, 0.000001))
  assert_true(close_to(pts[3], game.player.y, 0.000001))
  // is_protected 正反分支
  game.player.protection_left = 1.0
  assert_true(is_protected())
  game.player.protection_left = 0.0
  assert_false(is_protected())
  // 奖励相关 API 正反分支
  game.has_reward = true
  game.reward_text = "测试奖励"
  assert_true(has_reward())
  assert_eq(reward_text(), "测试奖励")
  clear_reward()
  assert_false(has_reward())
  assert_eq(reward_text(), "")
  // upgrade_choices 覆盖全部强化编号映射
  game.choices.clear()
  game.choices.push(AttackUp)
  game.choices.push(HpUp)
  game.choices.push(HasteUp)
  game.choices.push(TripleShot)
  game.choices.push(ScatterShot)
  game.choices.push(SpinShot)
  game.choices.push(DamageProtection)
  game.choices.push(MaxHpUp)
  assert_eq(upgrade_choices(), [0, 1, 2, 3, 4, 5, 6, 7])
  game.choices.clear()
  game.reset(1)
}
