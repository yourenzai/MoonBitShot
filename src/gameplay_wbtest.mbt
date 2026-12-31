///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
test "player initial stats, damage, invulnerability and heal" {
  let p = Player::new(100.0, 120.0)
  assert_eq(p.x, 100.0)
  assert_eq(p.y, 120.0)
  assert_eq(p.hp, 5.0)
  assert_eq(p.max_hp, 5.0)
  assert_eq(p.invuln, 0.0)
  assert_eq(p.radius, 18.0)
  assert_eq(p.speed, 180.0)
  assert_eq(p.range, 375.0)
  // 第一次受伤生效并进入无敌帧
  p.take_damage(1.0)
  assert_eq(p.hp, 4.0)
  assert_eq(p.invuln, 0.6)
  // 无敌帧期间再次受伤无效
  p.take_damage(5.0)
  assert_eq(p.hp, 4.0)
  // 无敌帧衰减到一半仍免伤
  p.update(0.3, false, false, false, false)
  assert_true(p.invuln > 0.0)
  p.take_damage(5.0)
  assert_eq(p.hp, 4.0)
  // 无敌帧结束后恢复受伤
  p.update(0.3, false, false, false, false)
  assert_true(p.invuln <= 0.000000001)
  p.take_damage(2.0)
  assert_eq(p.hp, 2.0)
  // 回血不超过最大生命
  p.hp = 1.0
  p.heal(2.0)
  assert_eq(p.hp, 3.0)
  p.heal(10.0)
  assert_eq(p.hp, 5.0)
  // 血量最低为 0
  p.invuln = 0.0
  p.take_damage(99.0)
  assert_eq(p.hp, 0.0)
}

///|
test "player movement normalization and map bounds" {
  let p = Player::new(field_w / 2.0, field_h / 2.0)
  let start_x = p.x
  let start_y = p.y
  // 右下斜向移动 1 秒：总位移应为 180，而不是两轴各 180
  p.update(1.0, false, true, false, true)
  let dx = p.x - start_x
  let dy = p.y - start_y
  assert_true(approx_eq(dx, 127.27922061357856, 0.000001))
  assert_true(approx_eq(dy, 127.27922061357856, 0.000001))
  assert_true(approx_eq((dx * dx + dy * dy).sqrt(), 180.0, 0.000001))
  // 左上边界夹回半径内
  let p2 = Player::new(5.0, 5.0)
  p2.update(0.0, false, false, false, false)
  assert_eq(p2.x, 18.0)
  assert_eq(p2.y, 18.0)
  // 右下边界夹回地图内
  let p3 = Player::new(field_w - 5.0, field_h - 5.0)
  p3.update(0.0, false, false, false, false)
  assert_eq(p3.x, field_w - 18.0)
  assert_eq(p3.y, field_h - 18.0)
  // 向右移动撞墙后停在边界
  let p4 = Player::new(field_w - 20.0, 100.0)
  p4.update(1.0, false, false, false, true)
  assert_eq(p4.x, field_w - 18.0)
}

///|
test "experience gain and doubled level requirement" {
  let p = Player::new(0.0, 0.0)
  assert_eq(p.level, 1)
  assert_eq(p.exp, 0)
  assert_eq(p.exp_need, 20)
  assert_eq(p.gain_exp(19), 0)
  assert_eq(p.exp, 19)
  assert_eq(p.level, 1)
  assert_eq(p.gain_exp(1), 1)
  assert_eq(p.level, 2)
  assert_eq(p.exp, 0)
  assert_eq(p.exp_need, 40)
  assert_eq(p.gain_exp(39), 0)
  assert_eq(p.gain_exp(1), 1)
  assert_eq(p.level, 3)
  assert_eq(p.exp_need, 80)
  assert_eq(p.gain_exp(80), 1)
  assert_eq(p.level, 4)
  assert_eq(p.exp_need, 160)
  // 溢出经验保留，需求继续翻倍
  assert_eq(p.gain_exp(170), 1)
  assert_eq(p.level, 5)
  assert_eq(p.exp, 10)
  assert_eq(p.exp_need, 320)
  // 一次获得大量经验时连续结算多级并保留溢出
  let p2 = Player::new(0.0, 0.0)
  assert_eq(p2.gain_exp(19), 0)
  assert_eq(p2.gain_exp(50), 2)
  assert_eq(p2.level, 3)
  assert_eq(p2.exp, 9)
  assert_eq(p2.exp_need, 80)
}

///|
test "orb pickup grants exp and opens level up choices" {
  let g = Game::new()
  g.orbs.push(Orb::new(g.player.x, g.player.y, 20))
  g.update_orbs(0.0)
  assert_eq(g.orbs.length(), 0)
  assert_eq(g.player.level, 2)
  assert_eq(g.player.exp, 0)
  assert_eq(g.player.exp_need, 40)
  assert_true(g.is_level_up)
  assert_eq(g.choices.length(), 3)
}

///|
test "attack and haste upgrades cap at level 3" {
  let p = Player::new(0.0, 0.0)
  assert_eq(p.attack_level, 0)
  assert_eq(p.haste_level, 0)
  for i = 0; i < 5; i = i + 1 {
    Upgrade::AttackUp.apply(p)
  }
  assert_eq(p.attack_level, 3)
  assert_eq(p.damage, 25.0)
  for i = 0; i < 5; i = i + 1 {
    Upgrade::HasteUp.apply(p)
  }
  assert_eq(p.haste_level, 3)
  assert_true(approx_eq(p.interval, 0.85 * 0.85 * 0.85, 0.000000001))
}

///|
test "heal on kill requires skill and caps at max hp" {
  let g = Game::new()
  // 未学习技能：即使随机数落在 2% 以内也不回血
  g.player.hp = 3.0
  g.player.heal_on_kill = false
  g.rng = Rng::new(72)
  g.enemies.push(Enemy::new(g.player.x + 1.0, g.player.y, 10.0, 0.0))
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 10.0))
  g.update_bullets(0.0)
  assert_eq(g.kills, 1)
  assert_eq(g.player.hp, 3.0)
  // 学习技能且随机数命中 2%：回复 1 点
  g.player.hp = 3.0
  g.player.heal_on_kill = true
  g.enemies.clear()
  g.bullets.clear()
  g.rng = Rng::new(72)
  g.enemies.push(Enemy::new(g.player.x + 1.0, g.player.y, 10.0, 0.0))
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 10.0))
  g.update_bullets(0.0)
  assert_eq(g.player.hp, 4.0)
  // 回血不会超过最大生命
  g.player.hp = 5.0
  g.enemies.clear()
  g.bullets.clear()
  g.rng = Rng::new(72)
  g.enemies.push(Enemy::new(g.player.x + 1.0, g.player.y, 10.0, 0.0))
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 10.0))
  g.update_bullets(0.0)
  assert_eq(g.player.hp, 5.0)
}

///|
test "triple shot and scatter shot flags" {
  let p = Player::new(0.0, 0.0)
  assert_false(p.triple_shot)
  assert_false(p.scatter_shot)
  assert_false(p.heal_on_kill)
  Upgrade::TripleShot.apply(p)
  assert_true(p.triple_shot)
  assert_false(p.scatter_shot)
  Upgrade::ScatterShot.apply(p)
  assert_true(p.scatter_shot)
  assert_false(p.triple_shot)
  // 再次获得三连发会反向替换散弹
  Upgrade::TripleShot.apply(p)
  assert_true(p.triple_shot)
  assert_false(p.scatter_shot)
  Upgrade::HpUp.apply(p)
  assert_true(p.heal_on_kill)
  assert_eq(Upgrade::from_int(3).name(p), "三连发")
  assert_eq(Upgrade::from_int(4).name(p), "散弹：五发扇形")
}

///|
test "scatter shot fires five fan bullets" {
  let g = Game::new()
  g.player.scatter_shot = true
  g.player.cooldown = 0.0
  g.enemies.push(Enemy::new(g.player.x + 100.0, g.player.y, 20.0, 0.0))
  g.update_weapon(0.0)
  assert_eq(g.bullets.length(), 5)
  assert_eq(g.pending_bullets.length(), 0)
  for i = 0; i < 5; i = i + 1 {
    let b = g.bullets[i]
    assert_eq(b.damage, g.player.damage)
    assert_true(approx_eq((b.vx * b.vx + b.vy * b.vy).sqrt(), 300.0, 0.000001))
  }
  // 中间一颗直射，外侧按扇形展开
  assert_true(approx_eq(g.bullets[2].vy, 0.0, 0.000000001))
  assert_true(g.bullets[0].vy < g.bullets[1].vy)
  assert_true(g.bullets[1].vy < g.bullets[2].vy)
  assert_true(g.bullets[2].vy < g.bullets[3].vy)
  assert_true(g.bullets[3].vy < g.bullets[4].vy)
  assert_eq(g.player.cooldown, g.player.interval)
}

///|
test "enemy stats for slime, big slime and green slime" {
  let slime = Enemy::new(0.0, 0.0, 20.0, slime_speed)
  assert_eq(slime_speed, 39.0)
  assert_eq(slime.hp, 20.0)
  assert_eq(slime.speed, 39.0)
  assert_eq(slime.damage, 1.0)
  assert_eq(slime.exp_value, 5)
  assert_eq(slime.radius, 15.0)
  assert_eq(slime.kind_id(), 0)
  let big = Enemy::new_big(0.0, 0.0, 20.0)
  assert_eq(big.hp, 40.0)
  assert_eq(big.speed, 19.5)
  assert_eq(big.damage, 1.0)
  assert_eq(big.exp_value, 10)
  assert_eq(big.radius, 45.0)
  assert_eq(big.kind_id(), 1)
  let green_slime = Enemy::new_green_slime(0.0, 0.0, 20.0)
  assert_eq(green_slime.hp, 10.0)
  assert_eq(green_slime.speed, 78.0)
  assert_eq(green_slime.damage, 1.0)
  assert_eq(green_slime.exp_value, 5)
  assert_eq(green_slime.radius, 15.0)
  assert_eq(green_slime.kind_id(), 2)
  // 受击扣血，血量归零才判定死亡
  assert_false(slime.take_damage(19.0))
  assert_eq(slime.hp, 1.0)
  assert_true(slime.take_damage(1.0))
  assert_eq(slime.hp, 0.0)
}

///|
test "enemy chases player and deals touch damage with cooldown" {
  let p = Player::new(100.0, 100.0)
  let e = Enemy::new(200.0, 100.0, 20.0, 50.0)
  e.update(1.0, p)
  assert_true(approx_eq(e.x, 150.0, 0.000001))
  assert_eq(e.y, 100.0)
  assert_eq(p.hp, 5.0)
  // 接触后造成伤害并进入 0.8 秒接触冷却
  let e2 = Enemy::new(120.0, 100.0, 20.0, 50.0)
  e2.update(0.1, p)
  assert_eq(p.hp, 4.0)
  assert_eq(p.invuln, 0.6)
  assert_true(approx_eq(e2.touch_cooldown, 0.8, 0.000000001))
  // 即使玩家无敌帧结束，接触冷却期间也不受伤
  p.invuln = 0.0
  e2.update(0.1, p)
  assert_eq(p.hp, 4.0)
  // 冷却结束后再次受伤
  e2.touch_cooldown = 0.0
  e2.update(0.1, p)
  assert_eq(p.hp, 3.0)
  // 大史莱姆接触伤害与普通史莱姆相同，为 1
  let p2 = Player::new(100.0, 100.0)
  let big = Enemy::new_big(130.0, 100.0, 20.0)
  big.update(0.1, p2)
  assert_eq(p2.hp, 4.0)
}

///|
test "circle collision hits" {
  assert_true(hits(0.0, 0.0, 4.0, 8.0, 0.0, 4.0))
  assert_false(hits(0.0, 0.0, 4.0, 8.01, 0.0, 4.0))
  assert_true(hits(0.0, 0.0, 4.0, 0.0, 0.0, 4.0))
  assert_true(hits(0.0, 0.0, 5.0, 3.0, 4.0, 2.0))
  assert_false(hits(0.0, 0.0, 2.0, 3.0, 4.0, 2.0))
  assert_true(hits(1.0, 2.0, 3.0, 4.0, 7.0, 3.0))
  assert_false(hits(1.0, 2.0, 3.0, 4.0, 8.0, 3.0))
}

///|
test "game over freezes game step" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.hp = 0.0
  g.step(0.016, false, false, false, false)
  assert_true(g.is_game_over)
  let elapsed = g.elapsed
  let px = g.player.x
  g.step(1.0, false, false, false, true)
  assert_eq(g.elapsed, elapsed)
  assert_eq(g.player.x, px)
  assert_true(approx_eq(elapsed, 0.016, 0.000000001))
}

///|
test "level up pause freezes game step and choose resumes" {
  let g = Game::new()
  g.spawn_timer = 999.0
  // 拾取经验触发升级三选一
  g.orbs.push(Orb::new(g.player.x, g.player.y, 20))
  g.update_orbs(0.0)
  assert_true(g.is_level_up)
  let center_x = g.player.x
  g.step(0.05, false, false, false, true)
  assert_eq(g.elapsed, 0.0)
  assert_eq(g.player.x, center_x)
  // 选择后暂停解除，逻辑继续推进
  g.choose(0)
  assert_false(g.is_level_up)
  g.step(0.05, false, false, false, true)
  assert_true(approx_eq(g.elapsed, 0.05, 0.000000001))
  assert_true(g.player.x > center_x)
}

///|
test "game reset restores initial state" {
  let g = Game::new()
  g.player.hp = 3.0
  g.player.invuln = 0.4
  g.player.damage = 25.0
  g.player.interval = 0.6
  g.player.cooldown = 0.2
  g.player.level = 5
  g.player.exp = 10
  g.player.exp_need = 160
  g.player.triple_shot = true
  g.player.scatter_shot = true
  g.player.heal_on_kill = true
  g.player.attack_level = 3
  g.player.haste_level = 2
  g.player.max_hp_level = 4
  g.player.max_hp = 9.0
  g.player.spin_level = 3
  g.player.spin_angle = 1.2
  g.player.damage_protection = true
  g.player.protection_left = 1.5
  g.enemies.push(Enemy::new(0.0, 0.0, 20.0, 39.0))
  g.bullets.push(Projectile::new(0.0, 0.0, 1.0, 0.0, 10.0))
  g.pending_bullets.push({ delay: 0.1, vx: 1.0, vy: 0.0, damage: 10.0, })
  g.enemy_bullets.push(EnemyBullet::new(0.0, 0.0, 0.0, 0.0, 1.0))
  g.has_reward = true
  g.reward_text = "测试奖励"
  g.orbs.push(Orb::new(0.0, 0.0, 5))
  g.choices.push(Upgrade::AttackUp)
  g.elapsed = 30.0
  g.kills = 9
  g.spawn_timer = 0.5
  g.is_level_up = true
  g.is_game_over = true
  g.reset(12345)
  assert_eq(g.player.x, field_w / 2.0)
  assert_eq(g.player.y, field_h / 2.0)
  assert_eq(g.player.hp, 5.0)
  assert_eq(g.player.max_hp, 5.0)
  assert_eq(g.player.invuln, 0.0)
  assert_eq(g.player.damage, 10.0)
  assert_eq(g.player.interval, 1.0)
  assert_eq(g.player.cooldown, 1.0)
  assert_eq(g.player.level, 1)
  assert_eq(g.player.exp, 0)
  assert_eq(g.player.exp_need, 20)
  assert_eq(g.player.attack_level, 0)
  assert_eq(g.player.haste_level, 0)
  assert_eq(g.player.max_hp_level, 0)
  assert_eq(g.player.spin_level, 0)
  assert_eq(g.player.spin_angle, 0.0)
  assert_false(g.player.damage_protection)
  assert_eq(g.player.protection_left, 0.0)
  assert_false(g.player.triple_shot)
  assert_false(g.player.scatter_shot)
  assert_false(g.player.heal_on_kill)
  assert_eq(g.enemies.length(), 0)
  assert_eq(g.bullets.length(), 0)
  assert_eq(g.pending_bullets.length(), 0)
  assert_eq(g.enemy_bullets.length(), 0)
  assert_false(g.has_reward)
  assert_eq(g.reward_text, "")
  assert_eq(g.orbs.length(), 0)
  assert_eq(g.choices.length(), 0)
  assert_eq(g.elapsed, 0.0)
  assert_eq(g.kills, 0)
  assert_eq(g.spawn_timer, 0.0)
  assert_false(g.is_level_up)
  assert_false(g.is_game_over)
  assert_eq(g.rng.next_int(), Rng::new(12345).next_int())
}

///|
test "spin shot orbits player, scales with level and has hit cooldown" {
  let p = Player::new(0.0, 0.0)
  p.spin_level = 1
  assert_true(approx_eq(p.spin_damage(), 5.0, 0.000001))
  assert_true(approx_eq(p.spin_radius(), 41.0, 0.000001))
  assert_true(approx_eq(p.spin_omega(), 4.0, 0.000001))
  p.spin_level = 2
  assert_true(approx_eq(p.spin_damage(), 6.0, 0.000001))
  assert_true(approx_eq(p.spin_radius(), 45.1, 0.000001))
  assert_true(approx_eq(p.spin_omega(), 4.4, 0.000001))
  p.spin_level = 3
  assert_true(approx_eq(p.spin_damage(), 7.0, 0.000001))
  assert_true(approx_eq(p.spin_radius(), 49.2, 0.000001))
  assert_true(approx_eq(p.spin_omega(), 4.8, 0.000001))
  let g = Game::new()
  g.player.spin_level = 3
  g.player.spin_angle = 0.0
  g.enemies.push(
    Enemy::new(g.player.x + g.player.spin_radius(), g.player.y, 100.0, 0.0),
  )
  g.update_spin(0.0)
  assert_eq(g.enemies.length(), 1)
  assert_eq(g.enemies[0].hp, 93.0)
  assert_eq(g.enemies[0].spin_cooldown, spin_hit_cooldown)
  // 冷却期间即使仍在碰撞位置也不再掉血
  g.player.spin_angle = 0.0
  g.update_spin(0.0)
  assert_eq(g.enemies[0].hp, 93.0)
  // 冷却结束后可以再次命中
  g.enemies[0].update(spin_hit_cooldown, g.player)
  g.player.spin_angle = 0.0
  g.update_spin(0.0)
  assert_eq(g.enemies[0].hp, 86.0)
  // 击杀后正常掉落经验球并增加击杀数
  g.enemies[0].hp = 5.0
  g.enemies[0].spin_cooldown = 0.0
  g.player.spin_angle = 0.0
  g.update_spin(0.0)
  assert_eq(g.enemies.length(), 0)
  assert_eq(g.kills, 1)
  assert_eq(g.orbs.length(), 1)
  // Lv2 有 2 颗球，另一颗在相反方向也能命中敌人
  let g2 = Game::new()
  g2.player.spin_level = 2
  g2.player.spin_angle = 0.0
  g2.enemies.push(
    Enemy::new(g2.player.x - g2.player.spin_radius(), g2.player.y, 100.0, 0.0),
  )
  g2.update_spin(0.0)
  assert_eq(g2.enemies[0].hp, 94.0)
}

///|
test "damage protection triggers at every 30 seconds and blocks damage" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.damage_protection = true
  // 29.98 秒跨过 30 秒整点应当触发保护
  g.elapsed = 29.98
  g.step(0.05, false, false, false, false)
  assert_true(g.player.protection_left > 1.9)
  // 保护期间不受伤
  g.player.hp = 5.0
  g.player.invuln = 0.0
  g.player.take_damage(1.0)
  assert_eq(g.player.hp, 5.0)
  // 保护结束后恢复正常受伤
  g.player.protection_left = 0.0
  g.player.take_damage(1.0)
  assert_eq(g.player.hp, 4.0)
  // 下一个整点是 60 秒，59.98 秒跨过 60 秒时再次触发
  g.player.hp = 5.0
  g.player.invuln = 0.0
  g.player.protection_left = 0.0
  g.elapsed = 59.98
  g.step(0.05, false, false, false, false)
  assert_true(g.player.protection_left > 1.9)
  // 61.5 秒不在整点，不应重复触发
  g.player.protection_left = 0.0
  g.elapsed = 61.5
  g.step(0.05, false, false, false, false)
  assert_eq(g.player.protection_left, 0.0)
}

///|
test "enemy hit flash triggers on bullet and spin hits and decays" {
  let slime = Enemy::new(0.0, 0.0, 20.0, slime_speed)
  let big = Enemy::new_big(0.0, 0.0, 20.0)
  let green = Enemy::new_green_slime(0.0, 0.0, 20.0)
  assert_eq(slime.hit_flash, 0.0)
  assert_eq(big.hit_flash, 0.0)
  assert_eq(green.hit_flash, 0.0)
  let g = Game::new()
  // 普通子弹命中后触发泛白并随时间衰减到 0
  let e1 = Enemy::new(g.player.x + 1.0, g.player.y, 20.0, 0.0)
  g.enemies.push(e1)
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 10.0))
  g.update_bullets(0.0)
  assert_eq(g.enemies.length(), 1)
  assert_eq(g.enemies[0].hit_flash, enemy_hit_flash_time)
  g.enemies[0].update(enemy_hit_flash_time / 2.0, g.player)
  assert_true(g.enemies[0].hit_flash > 0.0)
  g.enemies[0].update(enemy_hit_flash_time, g.player)
  assert_eq(g.enemies[0].hit_flash, 0.0)
  // 旋转弹命中同样触发泛白
  g.enemies.clear()
  g.player.spin_level = 1
  g.player.spin_angle = 0.0
  g.enemies.push(
    Enemy::new(g.player.x + g.player.spin_radius(), g.player.y, 20.0, 0.0),
  )
  g.update_spin(0.0)
  assert_eq(g.enemies.length(), 1)
  assert_eq(g.enemies[0].hit_flash, enemy_hit_flash_time)
}

///|
test "enemy spawn interval stays fixed at 2 seconds" {
  let g = Game::new()
  g.elapsed = 120.0
  g.spawn_timer = 0.01
  g.spawn_enemies(0.02)
  assert_eq(g.spawn_timer, 2.0)
}

///|
test "blue slime stats and ranged attack" {
  let blue = Enemy::new_blue_slime(0.0, 0.0, 20.0)
  assert_eq(blue.hp, 20.0)
  assert_eq(blue.speed, 19.5)
  assert_eq(blue.damage, 1.0)
  assert_eq(blue.exp_value, 5)
  assert_eq(blue.radius, 15.0)
  assert_eq(blue.kind_id(), 3)
  let g = Game::new()
  g.spawn_timer = 999.0
  g.enemies.push(Enemy::new_blue_slime(g.player.x + 200.0, g.player.y, 20.0))
  g.enemies[0].shoot_cooldown = 0.0
  g.update_enemies(0.0)
  assert_eq(g.enemy_bullets.length(), 1)
  assert_true(g.enemy_bullets[0].vx < 0.0)
  // 弹幕命中玩家扣血
  g.enemy_bullets.clear()
  g.player.hp = 5.0
  g.player.invuln = 0.0
  g.player.protection_left = 0.0
  g.enemy_bullets.push(EnemyBullet::new(g.player.x, g.player.y, 0.0, 0.0, 1.0))
  g.update_enemy_bullets(0.0)
  assert_eq(g.player.hp, 4.0)
  assert_eq(g.enemy_bullets.length(), 0)
}

///|
test "golden slime stats, field guard and kill reward" {
  let golden = Enemy::new_golden(0.0, 0.0, 20.0)
  assert_eq(golden.hp, 120.0)
  assert_eq(golden.speed, 78.0)
  assert_eq(golden.exp_value, 0)
  assert_eq(golden.radius, 36.0)
  assert_eq(golden.kind_id(), 4)
  let g = Game::new()
  g.enemies.push(Enemy::new_golden(g.player.x + 1.0, g.player.y, 20.0))
  assert_true(g.has_reward_enemy())
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 999.0))
  g.update_bullets(0.0)
  assert_eq(g.kills, 1)
  // 击杀金色史莱姆只掉落金色小球，拾取前不会弹出奖励
  assert_false(g.has_reward)
  assert_eq(g.orbs.length(), 1)
  assert_true(g.orbs[0].golden)
  assert_false(g.orbs[0].silver)
  assert_false(g.has_reward_enemy())
  // 玩家吸到金色小球后才获得随机技能奖励
  g.update_orbs(0.0)
  assert_eq(g.orbs.length(), 0)
  assert_true(g.has_reward)
  assert_true(g.reward_text.length() > 0)
}

///|
test "golden slime wanders and deals contact damage" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.hp = 5.0
  g.player.invuln = 0.0
  g.enemies.push(Enemy::new_golden(g.player.x, g.player.y, 20.0))
  let start_x = g.enemies[0].x
  let start_y = g.enemies[0].y
  g.update_enemies(0.1)
  // 接触玩家造成 1 点伤害
  assert_eq(g.player.hp, 4.0)
  let moved = (g.enemies[0].x - start_x).abs() +
    (g.enemies[0].y - start_y).abs()
  assert_true(moved > 0.1)
}

///|
test "silver slime stats, contact damage and large exp reward" {
  let silver = Enemy::new_silver(0.0, 0.0, 20.0)
  assert_eq(silver.hp, 60.0)
  assert_eq(silver.speed, 39.0)
  assert_eq(silver.damage, 1.0)
  assert_eq(silver.exp_value, 50)
  assert_eq(silver.radius, 15.0)
  assert_eq(silver.kind_id(), 5)
  // 银色史莱姆会主动追击并造成接触伤害
  let p = Player::new(100.0, 100.0)
  let s = Enemy::new_silver(115.0, 100.0, 20.0)
  s.update(0.1, p)
  assert_eq(p.hp, 4.0)
  // 击杀后掉落 50 点经验球
  let g = Game::new()
  g.enemies.push(Enemy::new_silver(g.player.x + 1.0, g.player.y, 20.0))
  assert_true(g.has_reward_enemy())
  g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 100.0))
  g.update_bullets(0.0)
  assert_eq(g.kills, 1)
  assert_eq(g.orbs.length(), 1)
  assert_eq(g.orbs[0].value, 50)
  assert_true(g.orbs[0].silver)
  assert_false(g.has_reward)
}

///|
test "mouse aim fires toward cursor and falls back to auto aim" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.cooldown = 0.0
  g.aim_active = true
  g.aim_x = g.player.x + 100.0
  g.aim_y = g.player.y - 50.0
  g.update_weapon(0.0)
  assert_eq(g.bullets.length(), 1)
  assert_true(g.bullets[0].vx > 0.0)
  assert_true(g.bullets[0].vy < 0.0)
  // 关闭鼠标瞄准且没有敌人时不开火
  let g2 = Game::new()
  g2.spawn_timer = 999.0
  g2.player.cooldown = 0.0
  g2.aim_active = false
  g2.update_weapon(0.0)
  assert_eq(g2.bullets.length(), 0)
}

///|
test "large exp orb queues multiple level ups sequentially" {
  let g = Game::new()
  g.player.exp = 19
  g.orbs.push(Orb::new(g.player.x, g.player.y, 50))
  g.update_orbs(0.0)
  assert_eq(g.player.level, 3)
  assert_eq(g.player.exp, 9)
  assert_eq(g.player.exp_need, 80)
  assert_true(g.is_level_up)
  assert_eq(g.pending_level_ups, 2)
  g.choose(0)
  assert_true(g.is_level_up)
  assert_eq(g.pending_level_ups, 1)
  g.choose(0)
  assert_false(g.is_level_up)
  assert_eq(g.pending_level_ups, 0)
}

///|
test "multiple exp orbs same frame do not overwrite level up choices" {
  let g = Game::new()
  g.player.exp = 19
  g.orbs.push(Orb::new(g.player.x, g.player.y, 1))
  g.orbs.push(Orb::new(g.player.x, g.player.y, 40))
  g.update_orbs(0.0)
  // 触发升级后停止拾取，剩余经验球留在场上
  assert_eq(g.orbs.length(), 1)
  assert_true(g.is_level_up)
  assert_eq(g.pending_level_ups, 1)
  g.choose(0)
  assert_false(g.is_level_up)
  g.update_orbs(0.0)
  assert_true(g.is_level_up)
  assert_eq(g.player.level, 3)
}

///|
test "spawn enemies outside map edges and away from player" {
  let g = Game::new()
  g.rng = Rng::new(20261210)
  let positions_x : Array[Double] = [18.0, 18.0, field_w / 2.0]
  let positions_y : Array[Double] = [270.0, 18.0, field_h / 2.0]
  for p = 0; p < 3; p = p + 1 {
    g.enemies.clear()
    g.player.x = positions_x[p]
    g.player.y = positions_y[p]
    for i = 0; i < 60; i = i + 1 {
      g.spawn_enemy_at_edge(Slime, 20.0)
      g.spawn_enemy_at_edge(BlueSlime, 20.0)
      g.spawn_enemy_at_edge(GoldenSlime, 20.0)
    }
    assert_eq(g.enemies.length(), 180)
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
      let dx = e.x - g.player.x
      let dy = e.y - g.player.y
      assert_true(dx * dx + dy * dy >= 250.0 * 250.0)
    }
  }
}

///|
test "enemies spawn outside map and walk into map" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.rng = Rng::new(7)
  g.player.x = field_w / 2.0
  g.player.y = field_h / 2.0
  g.spawn_enemy_at_edge(Slime, 20.0)
  let e = g.enemies[0]
  assert_true(e.x < 0.0 || e.x > field_w || e.y < 0.0 || e.y > field_h)
  let start_x = e.x
  let start_y = e.y
  g.update_enemies(0.05)
  let mdx = e.x - start_x
  let mdy = e.y - start_y
  let moved = (mdx * mdx + mdy * mdy).sqrt()
  assert_true(moved > 0.0)
  assert_true(moved <= 39.0 * 0.05 + 0.001)
  for i = 0; i < 400; i = i + 1 {
    g.update_enemies(0.05)
  }
  assert_true(e.x >= 0.0 && e.x <= field_w && e.y >= 0.0 && e.y <= field_h)
  // 金色史莱姆同样先从地图外走进来，再开始随机漫步
  g.enemies.clear()
  g.rng = Rng::new(11)
  g.spawn_enemy_at_edge(GoldenSlime, 20.0)
  let golden = g.enemies[0]
  assert_true(golden.entering_map)
  assert_true(
    golden.x < 0.0 || golden.x > field_w || golden.y < 0.0 || golden.y > field_h,
  )
  for i = 0; i < 400; i = i + 1 {
    g.update_enemies(0.05)
  }
  assert_false(golden.entering_map)
  assert_true(golden.x >= golden.radius && golden.x <= field_w - golden.radius)
  assert_true(golden.y >= golden.radius && golden.y <= field_h - golden.radius)
}

///|
test "game step pauses while reward overlay is pending" {
  let g = Game::new()
  g.has_reward = true
  g.spawn_timer = 999.0
  g.step(0.05, false, false, false, true)
  assert_eq(g.elapsed, 0.0)
  assert_eq(g.player.x, field_w / 2.0)
}

///|
test "golden reward can be accepted or rejected" {
  let g = Game::new()
  // 只让攻击力进入奖励池，确保随机奖励确定为 AttackUp
  g.player.heal_on_kill = true
  g.player.haste_level = 3
  g.player.spin_level = 3
  g.player.damage_protection = true
  g.player.max_hp_level = 5
  g.player.triple_shot = true
  g.player.scatter_shot = true
  g.player.attack_level = 0
  let before = g.player.damage
  // 拒绝：不应用强化
  g.grant_reward()
  assert_true(g.has_reward)
  assert_eq(g.player.damage, before)
  g.reject_reward()
  assert_false(g.has_reward)
  assert_eq(g.player.damage, before)
  // 接受：应用暂存的强化
  g.grant_reward()
  assert_true(g.has_reward)
  assert_eq(g.player.damage, before)
  g.accept_reward()
  assert_false(g.has_reward)
  assert_eq(g.player.damage, before + 5.0)
  assert_eq(g.player.attack_level, 1)
}

///|
test "enemy bullets only disappear after leaving the map" {
  let b = EnemyBullet::new(field_w / 2.0, field_h / 2.0, 0.0, 0.0, 1.0)
  b.update(10.0)
  assert_false(b.is_dead())
  let right_out = EnemyBullet::new(field_w + 40.0, field_h / 2.0, 0.0, 0.0, 1.0)
  assert_true(right_out.is_dead())
  let top_out = EnemyBullet::new(field_w / 2.0, -40.0, 0.0, 0.0, 1.0)
  assert_true(top_out.is_dead())
  let inside_edge = EnemyBullet::new(
    field_w - 2.0,
    field_h - 2.0,
    0.0,
    0.0,
    1.0,
  )
  assert_false(inside_edge.is_dead())
  let near_edge_outside = EnemyBullet::new(-10.0, field_h / 2.0, 0.0, 0.0, 1.0)
  assert_false(near_edge_outside.is_dead())
}

///|
test "blue slime only shoots after entering the map" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.x = field_w / 2.0
  g.player.y = field_h / 2.0
  g.enemies.push(Enemy::new_blue_slime(-10.0, g.player.y, 20.0))
  g.enemies[0].shoot_cooldown = 0.0
  g.update_enemies(0.0)
  assert_eq(g.enemy_bullets.length(), 0)
  g.enemies[0].x = 10.0
  g.enemies[0].shoot_cooldown = 0.0
  g.update_enemies(0.0)
  assert_eq(g.enemy_bullets.length(), 1)
}

///|
test "player attacks cannot hit enemies outside the map" {
  let g = Game::new()
  g.spawn_timer = 999.0
  g.player.x = 18.0
  g.player.y = 270.0
  // 一只还在地图左侧外面的史莱姆
  g.enemies.push(Enemy::new(-35.0, 270.0, 20.0, 0.0))
  g.bullets.push(Projectile::new(18.0, 270.0, -300.0, 0.0, 20.0))
  for i = 0; i < 10; i = i + 1 {
    g.update_bullets(0.05)
  }
  assert_eq(g.enemies.length(), 1)
  assert_eq(g.kills, 0)
  // 自动瞄准也不会锁定地图外的敌人
  let g2 = Game::new()
  g2.spawn_timer = 999.0
  g2.player.x = 18.0
  g2.player.y = 270.0
  g2.player.cooldown = 0.0
  g2.enemies.push(Enemy::new(-10.0, 270.0, 20.0, 0.0))
  g2.update_weapon(0.0)
  assert_eq(g2.bullets.length(), 0)
  // 敌人走进地图后可以被正常命中
  g.enemies[0].x = 10.0
  g.bullets.clear()
  g.bullets.push(Projectile::new(18.0, 270.0, -300.0, 0.0, 20.0))
  g.update_bullets(0.05)
  assert_eq(g.enemies.length(), 0)
  assert_eq(g.kills, 1)
  // 子弹离开地图后仍存留，直到寿命耗尽
  let b = Projectile::new(-100.0, -100.0, 0.0, 0.0, 10.0)
  b.update(0.5)
  assert_false(b.is_dead())
  b.update(2.0)
  assert_true(b.is_dead())
}

///|
test "full heal restores max hp and does not prevent death" {
  let p = Player::new(0.0, 0.0)
  assert_eq(Upgrade::from_int(8).name(p), "满血复活：立即回满血量")
  p.max_hp = 8.0
  p.hp = 2.0
  Upgrade::Revive.apply(p)
  assert_eq(p.hp, 8.0)
  // 满血复活只是回血，受到致命伤害仍会死亡
  p.invuln = 0.0
  p.take_damage(99.0)
  assert_eq(p.hp, 0.0)
}

///|
test "full heal skill enters upgrade choices at about 2 percent" {
  let g = Game::new()
  g.player.attack_level = 3
  g.player.heal_on_kill = true
  g.player.haste_level = 3
  g.player.spin_level = 3
  g.player.damage_protection = true
  g.player.max_hp_level = 5
  g.player.triple_shot = true
  g.player.scatter_shot = true
  let mut seen = 0
  for seed = 1; seed <= 1000; seed = seed + 1 {
    g.rng = Rng::new(seed)
    g.choices.clear()
    g.is_level_up = false
    g.roll_choices()
    if g.choices.length() == 1 && g.choices[0] is Revive {
      seen = seen + 1
    }
  }
  assert_true(seen > 5 && seen < 45)
}
