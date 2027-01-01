///|
#derive(Eq)
pub(all) enum ReadingUnit {
  Watt
  WattHour
}

///|
/// 输入是区间平均有功功率或者区间电量。None 表示缺测，0 表示实际为零。
#derive(Eq)
pub(all) struct Meter {
  id : String
  unit : ReadingUnit
  readings : Array[Int32?]
}

///|
#derive(Eq, ToJson)
pub(all) struct Peak {
  watt_minutes : Int64
  average_w : Double
  starts : Array[Int32]
}

///|
#derive(Eq, ToJson)
pub(all) struct Summary {
  eligible : Int32
  valid : Int32
  peak : Peak?
}

///|
fn convert(g : Grid, m : Meter) -> Result[Array[Int64], String] {
  guard !m.id.trim().is_empty() && m.id.length() <= 128 else {
    return Err("表名不能为空或超过 128 个 UTF-16 单元")
  }
  guard g.count == m.readings.length() else {
    return Err(
      "表 \{m.id} 需要 \{g.count} 个读数，缺测时请显式留空",
    )
  }
  let factor = match m.unit {
    Watt => g.interval.to_int64()
    WattHour => 60L
  }
  let values = []
  for i, reading in m.readings {
    match reading {
      None => values.push(-1L)
      Some(v) => {
        guard v >= 0 && v <= 1000000000 else {
          return Err(
            "表 \{m.id} 第 \{i+1} 个值须在 0 至 1000000000 之间",
          )
        }
        values.push(v.to_int64() * factor)
      }
    }
  }
  Ok(values)
}

///|
/// 只在完整的窗口结尾比较能量。负值只标记内部缺测，永远不参与求和。
fn visit(
  g : Grid,
  l : Layout,
  values : Array[Int64],
  f : (Int32, Int64) -> Unit,
) -> Unit {
  let mut total = 0L
  let mut absent = 0
  for i in l.offset..<values.length() {
    if values[i] < 0L {
      absent += 1
    } else {
      total += values[i]
    }
    if i >= l.offset + l.size {
      let old = values[i - l.size]
      if old < 0L {
        absent -= 1
      } else {
        total -= old
      }
    }
    let left = i + 1 - l.size
    if left < l.offset || (left - l.offset) % l.stride != 0 || absent != 0 {
      continue
    }
    f(g.start + left * g.interval, total)
  }
}

///|
fn sweep(g : Grid, l : Layout, values : Array[Int64]) -> Summary {
  let mut valid = 0
  let mut best = -1L
  let starts = []
  visit(g, l, values, (at, total) => {
    valid += 1
    if total > best {
      best = total
      starts.clear()
    }
    if total == best {
      starts.push(at)
    }
  })
  let peak = if valid == 0 {
    None
  } else {
    Some(Peak::{
      watt_minutes: best,
      average_w: best.to_double() / g.window.to_double(),
      starts,
    })
  }
  { eligible: l.windows, valid, peak, }
}

///|
/// 复核单表。返回覆盖整段的有效窗口数和并列最大窗口的起始分钟。
pub fn measure(grid : Grid, meter : Meter) -> Result[Summary, String] {
  let layout = grid.layout()
  match layout {
    Err(e) => Err(e)
    Ok(l) => convert(grid, meter).map(v => sweep(grid, l, v))
  }
}
