///|
#derive(Eq, ToJson)
pub(all) struct Episode {
  start : Int32
  stop : Int32
  windows : Int32
  worst_start : Int32
  max_excess_wm : Int64
}

///|
/// 按相邻的有效窗口聚合。相等不算超限，缺读或未超限会打断一段记录。
pub fn excursions(
  grid : Grid,
  meters : Array[Meter],
  limit_w : Int32,
) -> Result[Array[Episode], String] {
  guard limit_w >= 0 else { return Err("阈值不能小于零") }
  let (layout, values, _) = match assemble(grid, meters) {
    Ok(x) => x
    Err(e) => return Err(e)
  }
  let bound = limit_w.to_int64() * grid.window.to_int64()
  let result : Array[Episode] = []
  visit(grid, layout, values, (start, total) => {
    if total > bound {
      let excess = total - bound
      let index = result.length() - 1
      let stop = start + grid.window
      if index >= 0 && result[index].stop - grid.window == start - grid.step {
        let prev = result[index]
        let replace = excess > prev.max_excess_wm
        result[index] = {
          start: prev.start,
          stop,
          windows: prev.windows + 1,
          worst_start: if replace {
            start
          } else {
            prev.worst_start
          },
          max_excess_wm: if replace {
            excess
          } else {
            prev.max_excess_wm
          },
        }
      } else {
        result.push({
          start,
          stop,
          windows: 1,
          worst_start: start,
          max_excess_wm: excess,
        })
      }
    }
  })
  Ok(result)
}
