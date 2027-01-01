///|
#derive(Eq)
pub(all) struct Evidence {
  id : String
  watt_minutes : Int64?
  lines : Array[Int32?]
  missing : Array[Int32]
}

///|
fn[T : ToJson] nullable(v : T?) -> Json {
  match v {
    Some(x) => Json(x)
    None => @json.null
  }
}

///|
pub impl ToJson for Evidence with fn to_json(self) {
  {
    "id": Json(self.id),
    "watt_minutes": nullable(self.watt_minutes),
    "lines": Json(self.lines.map(v => nullable(v))),
    "missing": Json(self.missing),
  }
}

///|
#derive(Eq, ToJson)
pub(all) struct Window {
  start : Int32
  stop : Int32
  average_w : Double?
  sources : Array[Evidence]
}

///|
/// 给定一个实际窗口起点，复原该窗各表的能量、CSV 来源与缺读时间。
pub fn trace(grid : Grid, data : Import, at : Int32) -> Result[Window, String] {
  let layout = match grid.layout() {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  guard grid.start == data.start && grid.interval == data.interval else {
    return Err("采样起点和间隔与导入时不一致")
  }
  guard data.meters.length() >= 1 &&
    data.meters.length() <= 512 &&
    data.lines.length() == data.meters.length() &&
    grid.count <= 1000000 / data.meters.length() else {
    return Err("来源表数量无效")
  }
  guard at >= grid.start && (at - grid.start) % grid.interval == 0 else {
    return Err("起点不在采样格点")
  }
  let k = (at - grid.start) / grid.interval
  guard k >= layout.offset &&
    k <= grid.count - layout.size &&
    (k - layout.offset) % layout.stride == 0 else {
    return Err("起点未落在候选窗口中")
  }
  let mut total = 0L
  let mut complete = true
  let seen : Map[String, Bool] = Map([])
  let sources = []
  for j, m in data.meters {
    guard data.lines[j].length() == grid.count && !seen.contains(m.id) else {
      return Err("来源表结构无效")
    }
    seen[m.id] = true
    let values = match convert(grid, m) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let mut sum = 0L
    let missing = []
    let lines = []
    for i in k..<(k + layout.size) {
      let n = data.lines[j][i]
      if n is Some(num) && num < 1 {
        return Err("行号必须为正数")
      }
      if values[i] >= 0L && n == None {
        return Err("非空读数缺少来源")
      }
      lines.push(n)
      if values[i] < 0L {
        missing.push(grid.start + i * grid.interval)
        complete = false
      } else {
        sum += values[i]
      }
    }
    total += sum
    sources.push(Evidence::{
      id: m.id,
      watt_minutes: if missing.is_empty() {
        Some(sum)
      } else {
        None
      },
      lines,
      missing,
    })
  }
  Ok({
    start: at,
    stop: at + grid.window,
    average_w: if complete {
      Some(total.to_double() / grid.window.to_double())
    } else {
      None
    },
    sources,
  })
}
