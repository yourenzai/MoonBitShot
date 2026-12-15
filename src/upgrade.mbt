///|
/// 第一版只有三种强化。用 enum 而不是字符串，
/// 因为 JS 只传数字 0/1/2 回来，我们还得再认出来。
priv enum Upgrade {
  AttackUp
  HpUp
  HasteUp
}

///|
fn Upgrade::from_int(id : Int32) -> Upgrade {
  match id {
    1 => HpUp
    2 => HasteUp
    _ => AttackUp
  }
}

///|
/// 把强化作用到玩家身上。注意这里不暂停、不回血以外的副作用，
/// 保持"一个选项只改一件事"。
fn Upgrade::apply(self : Upgrade, player : Player) -> Unit {
  match self {
    AttackUp => player.damage = player.damage + 5.0
    HpUp => {
      player.max_hp = player.max_hp + 20.0
      player.heal(20.0)
    }
    HasteUp => player.interval = player.interval * 0.85
  }
}

///|
fn Upgrade::name(self : Upgrade) -> String {
  match self {
    AttackUp => "攻击力 +5"
    HpUp => "最大生命 +20，并回血 20"
    HasteUp => "攻击速度 +15%"
  }
}
