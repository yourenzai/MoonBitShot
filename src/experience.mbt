///|
/// 经验球：死掉敌人留在地上的小方块，玩家走过去自动吸。
priv struct Orb {
  mut x : Double
  mut y : Double
  value : Int32
  silver : Bool
  golden : Bool
}

///|
fn Orb::new(x : Double, y : Double, value : Int32) -> Orb {
  { x, y, value, silver: false, golden: false, }
}

///|
/// 银色史莱姆掉落的经验球，绘制时会闪烁银色光芒。
fn Orb::new_silver(x : Double, y : Double, value : Int32) -> Orb {
  { x, y, value, silver: true, golden: false, }
}

///|
/// 金色史莱姆掉落的金色小球，拾取后才会获得随机技能奖励。
fn Orb::new_golden(x : Double, y : Double) -> Orb {
  { x, y, value: 0, silver: false, golden: true, }
}
