///|
test "upgrade card caps and exclusions" {
  let g = Game::new()
  g.player.attack_level = 3
  g.player.haste_level = 3
  g.player.heal_on_kill = true
  g.player.triple_shot = true
  g.player.scatter_shot = true
  g.player.spin_level = 3
  g.player.damage_protection = true
  g.player.max_hp_level = 5
  g.roll_choices()
  assert_eq(g.choices.length(), 0)
  assert_false(g.is_level_up)
  // reset and verify maxed attack/haste are excluded even when other cards remain
  let g2 = Game::new()
  g2.player.attack_level = 3
  g2.player.haste_level = 3
  g2.player.spin_level = 3
  g2.player.damage_protection = true
  g2.player.max_hp_level = 5
  g2.player.triple_shot = true
  g2.player.scatter_shot = true
  g2.roll_choices()
  assert_true(g2.choices.length() >= 1 && g2.choices.length() <= 2)
  let mut has_hp = false
  for i = 0; i < g2.choices.length(); i = i + 1 {
    if g2.choices[i] is HpUp {
      has_hp = true
    } else {
      assert_true(g2.choices[i] is Revive)
    }
  }
  assert_true(has_hp)
  // owned heal-on-kill card must not appear again
  let g3 = Game::new()
  g3.player.heal_on_kill = true
  g3.roll_choices()
  let mut has_heal = false
  for i = 0; i < g3.choices.length(); i = i + 1 {
    if g3.choices[i] is HpUp {
      has_heal = true
    }
  }
  assert_false(has_heal)
}

///|
test "upgrade apply levels" {
  let p = Player::new(0.0, 0.0)
  Upgrade::AttackUp.apply(p)
  assert_eq(p.damage, 15.0)
  Upgrade::AttackUp.apply(p)
  assert_eq(p.damage, 20.0)
  Upgrade::AttackUp.apply(p)
  assert_eq(p.damage, 25.0)
  Upgrade::AttackUp.apply(p)
  assert_eq(p.damage, 25.0)
  assert_eq(p.attack_level, 3)
  Upgrade::HasteUp.apply(p)
  assert_eq(p.haste_level, 1)
  assert_true((p.interval - 0.85).abs() < 0.000001)
  Upgrade::TripleShot.apply(p)
  assert_true(p.triple_shot)
  Upgrade::ScatterShot.apply(p)
  assert_true(p.scatter_shot)
  assert_false(p.triple_shot)
  Upgrade::TripleShot.apply(p)
  assert_true(p.triple_shot)
  assert_false(p.scatter_shot)
  assert_eq(Upgrade::HpUp.name(p), "击杀回血：2% 概率回复 1 HP")
  assert_eq(Upgrade::ScatterShot.name(p), "散弹：五发扇形")
  Upgrade::SpinShot.apply(p)
  assert_eq(p.spin_level, 1)
  assert_true((p.spin_damage() - 12.5).abs() < 0.000001)
  Upgrade::SpinShot.apply(p)
  Upgrade::SpinShot.apply(p)
  Upgrade::SpinShot.apply(p)
  assert_eq(p.spin_level, 3)
  assert_true((p.spin_damage() - 17.5).abs() < 0.000001)
  assert_eq(
    Upgrade::from_int(5).name(Player::new(0.0, 0.0)),
    "旋转弹：环绕子弹，伤害 50%（Lv.0/3）",
  )
  Upgrade::DamageProtection.apply(p)
  assert_true(p.damage_protection)
  assert_eq(
    Upgrade::from_int(6).name(Player::new(0.0, 0.0)),
    "伤害保护：每 30 秒获得 2 秒无敌",
  )
  let p2 = Player::new(0.0, 0.0)
  assert_eq(p2.hp, 5.0)
  assert_eq(p2.max_hp, 5.0)
  for i = 0; i < 7; i = i + 1 {
    Upgrade::MaxHpUp.apply(p2)
  }
  assert_eq(p2.max_hp_level, 5)
  assert_eq(p2.max_hp, 10.0)
  assert_eq(p2.hp, 10.0)
  assert_eq(
    Upgrade::from_int(7).name(Player::new(0.0, 0.0)),
    "提高生命上限：最大生命 +1（Lv.0/5）",
  )
}

///|
test "heal on kill triggers only after acquired" {
  let g = Game::new()
  g.player.hp = 3.0
  g.player.heal_on_kill = true
  // find a seed where the next rng roll is under 2% and verify heal
  let mut healed = false
  for seed = 1; seed < 1000; seed = seed + 1 {
    g.player.hp = 3.0
    g.player.heal_on_kill = true
    g.rng = Rng::new(seed)
    g.enemies.clear()
    g.bullets.clear()
    g.orbs.clear()
    let e = Enemy::new(g.player.x + 1.0, g.player.y, 20.0, 65.0)
    g.enemies.push(e)
    g.bullets.push(Projectile::new(g.player.x, g.player.y, 0.0, 0.0, 20.0))
    g.update_bullets(0.0)
    if g.player.hp == 4.0 {
      healed = true
      break
    }
  }
  assert_true(healed)
}

///|
test "triple shot fires sequentially from the player" {
  let g = Game::new()
  g.player.triple_shot = true
  g.player.cooldown = 0.0
  g.enemies.push(Enemy::new(g.player.x + 100.0, g.player.y, 20.0, 0.0))
  g.update_weapon(0.0)
  assert_eq(g.bullets.length(), 1)
  assert_eq(g.pending_bullets.length(), 2)
  assert_eq(g.bullets[0].x, g.player.x)
  assert_eq(g.bullets[0].y, g.player.y)
  g.update_pending_bullets(0.2)
  assert_eq(g.bullets.length(), 2)
  assert_eq(g.pending_bullets.length(), 1)
  assert_eq(g.bullets[1].x, g.player.x)
  assert_eq(g.bullets[1].y, g.player.y)
  g.update_pending_bullets(0.2)
  assert_eq(g.bullets.length(), 3)
  assert_eq(g.pending_bullets.length(), 0)
  assert_eq(g.bullets[2].x, g.player.x)
  assert_eq(g.bullets[2].y, g.player.y)
}
