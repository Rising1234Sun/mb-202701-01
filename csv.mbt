///|
/// lines 与 meters 同序，元素为从 1 开始的 CSV 原始行号。没有这一行时为 None。
#derive(Eq)
pub(all) struct Import {
  start : Int32
  interval : Int32
  meters : Array[Meter]
  lines : Array[Array[Int32?]]
}

///|
fn decimal(s : StringView) -> Int32? {
  if s.is_empty() || s.length() > 10 {
    return None
  }
  let mut x = 0L
  for digit in s {
    if !digit.is_ascii_digit() {
      return None
    }
    x = x * 10L + (digit.to_int() - 48).to_int64()
  }
  if x > 2147483647L {
    None
  } else {
    Some(x.to_int())
  }
}

///|
/// 输入为不带引号的 minute,meter,unit,value。按给定的表名清单检查整表缺失。
pub fn read_csv(
  grid : Grid,
  expected : Array[String],
  text : String,
) -> Result[Import, String] {
  if grid.layout() is Err(e) {
    return Err(e)
  }
  guard expected.length() >= 1 &&
    expected.length() <= 512 &&
    grid.count <= 1000000 / expected.length() else {
    return Err("请核对表数和总读数上限")
  }
  guard text.length() <= 64000000 else { return Err("文件过大") }
  let indices : Map[String, Int32] = Map([])
  for i, name in expected {
    guard !name.trim().is_empty() &&
      name.length() <= 128 &&
      name.trim() == name[:] &&
      !name[:].contains_any(chars=",\"\r\n") &&
      !indices.contains(name) else {
      return Err(
        "请使用唯一的非空表名，不能含引号、逗号或换行",
      )
    }
    indices[name] = i
  }
  let data : Array[Array[Int32?]] = Array::makei(expected.length(), _ => {
    Array::make(grid.count, None)
  })
  let lines : Array[Array[Int32?]] = Array::makei(expected.length(), _ => {
    Array::make(grid.count, None)
  })
  let units : Array[ReadingUnit?] = Array::make(expected.length(), None)
  let mut row = 0
  for raw in text.split("\n") {
    row += 1
    guard raw.length() <= 384 else { return Err("第 \{row} 行过长") }
    let line = raw.trim()
    if row == 1 {
      guard line == "minute,meter,unit,value" ||
        line == "\uFEFFminute,meter,unit,value" else {
        return Err("首行必须为 minute,meter,unit,value")
      }
      continue
    }
    if line.is_empty() {
      continue
    }
    guard line.split(",").to_array() is [time, tag, scale, field] else {
      return Err("第 \{row} 行需要四列")
    }
    let name = tag.trim().to_owned()
    guard indices.get(name) is Some(i) else {
      return Err("第 \{row} 行表名不在清单中")
    }
    guard decimal(time.trim()) is Some(at) &&
      at >= grid.start &&
      (at - grid.start) % grid.interval == 0 &&
      (at - grid.start) / grid.interval < grid.count else {
      return Err("第 \{row} 行时间超出范围或未按采样间隔对齐")
    }
    let k = (at - grid.start) / grid.interval
    if lines[i][k] is Some(prev) {
      return Err("第 \{row} 行与第 \{prev} 行的表名和时间重复")
    }
    let unit : ReadingUnit = match scale.trim() {
      "W" => Watt
      "Wh" => WattHour
      _ => return Err("第 \{row} 行单位应为 W 或 Wh")
    }
    if units[i] is Some(prior) && prior != unit {
      return Err("第 \{row} 行中途改变了单位")
    }
    units[i] = Some(unit)
    lines[i][k] = Some(row)
    if !field.trim().is_empty() {
      guard decimal(field.trim()) is Some(value) && value <= 1000000000 else {
        return Err(
          "第 \{row} 行读数须为 0 至 1000000000 的十进制整数",
        )
      }
      data[i][k] = Some(value)
    }
  }
  let meters = []
  for i, id in expected {
    guard units[i] is Some(unit) else {
      return Err("缺少整张表 \{id} 的记录")
    }
    meters.push(Meter::{ id, unit, readings: data[i], })
  }
  Ok({ start: grid.start, interval: grid.interval, meters, lines, })
}
