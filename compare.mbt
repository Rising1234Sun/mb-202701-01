///|
#derive(Eq, ToJson)
pub(all) struct Gap {
  id : String
  start : Int32
  stop : Int32
}

///|
#derive(Eq, ToJson)
pub(all) struct Contrast {
  fixed : Site
  rolling : Site
  delta_wm : Int64?
  gaps : Array[Gap]
}

///|
/// 两组窗口共用一个锚点。只有两种口径下的候选窗口均完整时才给出差额。
pub fn compare(grid : Grid, meters : Array[Meter]) -> Result[Contrast, String] {
  let rolling = match audit(grid, meters) {
    Ok(s) => s
    Err(e) => return Err(e)
  }
  let fixed = match audit({ ..grid, step: grid.window, }, meters) {
    Ok(s) => s
    Err(e) => return Err(e)
  }
  let f = fixed.simultaneous
  let r = rolling.simultaneous
  let delta_wm = match (f.peak, r.peak) {
    (Some(a), Some(b)) if f.valid == f.eligible && r.valid == r.eligible =>
      Some(b.watt_minutes - a.watt_minutes)
    _ => None
  }
  let gaps = []
  for meter in meters {
    let mut first = -1
    for i in 0..<(grid.count + 1) {
      if i < grid.count && meter.readings[i] == None {
        if first < 0 {
          first = i
        }
      } else if first >= 0 {
        gaps.push(Gap::{
          id: meter.id,
          start: grid.start + grid.interval * first,
          stop: grid.start + grid.interval * i,
        })
        first = -1
      }
    }
  }
  Ok({ fixed, rolling, delta_wm, gaps, })
}
