///|
/// 经验球：死掉敌人留在地上的小方块，玩家走过去自动吸。
priv struct Orb {
  mut x : Double
  mut y : Double
  value : Int32
}

///|
fn Orb::new(x : Double, y : Double, value : Int32) -> Orb {
  { x, y, value, }
}
