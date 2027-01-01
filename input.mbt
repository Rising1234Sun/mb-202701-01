///|
/// 限制所有数值使用原始十进制非负整数，避免先转浮点后接受被舍入的非整数。
fn exact_values(v : Json) -> Bool {
  match v {
    Number(_, repr=Some(s)) => decimal(s[:]) != None
    Number(_, ..) => false
    Object(o) => {
      for _, item in o {
        if !exact_values(item) {
          return false
        }
      }
      true
    }
    Array(a) => a.iter().all(exact_values)
    _ => true
  }
}

///|
#derive(FromJson)
priv struct Channel {
  id : String
  unit : String
  readings : Array[Json]
}

///|
fn read_arrays(g : Grid, raw : Array[Json]) -> Result[Import, String] {
  guard raw.length() > 0 &&
    raw.length() <= 512 &&
    g.count <= 1000000 / raw.length() else {
    return Err("表数或读数总量越界")
  }
  let meters = []
  let lines = []
  for i, item in raw {
    guard item is Object(o) && o.length() == 3 else {
      return Err("meters[\{i}] 需要 id、unit、readings")
    }
    let m : Channel = @json.from_json(item) catch {
      _ => return Err("表 \{i+1} 格式错误")
    }
    guard m.readings.length() == g.count else {
      return Err("表 \{i+1} 的 readings 长度与 count 不符")
    }
    let unit : ReadingUnit = match m.unit {
      "W" => Watt
      "Wh" => WattHour
      _ => return Err("表 \{i+1} 的单位应为 W 或 Wh")
    }
    let readings = []
    for k, x in m.readings {
      match x {
        Null => readings.push(None)
        Number(v, ..) => readings.push(Some(v.to_int()))
        _ => return Err("表 \{i+1} 第 \{k+1} 项须为整数或 null")
      }
    }
    meters.push(Meter::{ id: m.id, unit, readings, })
    lines.push(Array::makei(g.count, j => Some(j + 1)))
  }
  Ok({ start: g.start, interval: g.interval, meters, lines, })
}

///|
fn first(
  grid : Grid,
  data : Import,
  summary : Summary,
) -> Result[Window?, String] {
  match summary.peak {
    None => Ok(None)
    Some(p) => trace(grid, data, p.starts[0]).map(w => Some(w))
  }
}

///|
/// 接受 grid 与 meters，或 grid、ids 和 csv。可指定 at 回查一个滚动窗口。
pub fn report(input : String, csv? : String) -> Result[Json, String] {
  guard input.length() <= 64000000 else { return Err("输入过大") }
  let root = @json.parse(
    input,
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    _ => return Err("JSON 格式错误、深度超限或键名重复")
  }
  guard exact_values(root) else {
    return Err(
      "数值必须是无符号十进制整数，不接受小数和指数",
    )
  }
  guard root is Object(fields) &&
    fields.get("grid") is Some(Object(spec)) &&
    spec.length() == 6 else {
    return Err("需要 grid 的六项设置")
  }
  for k, v in fields {
    guard !(v is Null) else { return Err("字段 \{k} 不能为空") }
    match k {
      "grid" | "meters" | "csv" | "ids" | "at" | "limit_w" => ()
      _ => return Err("不支持字段 \{k}")
    }
  }
  if csv is Some(s) {
    guard !fields.contains("csv") else {
      return Err("CSV 输入只能指定一次")
    }
    fields["csv"] = Json(s)
  }
  let grid : Grid = @json.from_json(Json::object(spec)) catch {
    _ => return Err("grid 字段无效")
  }
  let rolling = match grid.layout() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let fixed_grid = { ..grid, step: grid.window, }
  let fixed = match fixed_grid.layout() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let (source, parsed) = match
    (fields.get("meters"), fields.get("ids"), fields.get("csv")) {
    (Some(Array(a)), None, None) => ("index", read_arrays(grid, a))
    (None, Some(ids), Some(String(csv))) => {
      let names : Array[String] = @json.from_json(ids) catch {
        _ => return Err("ids 需要表名数组")
      }
      ("csv", read_csv(grid, names, csv))
    }
    _ => return Err("请选择 meters 数组，或 ids 与 csv 组合")
  }
  let data = match parsed {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let result = match compare(grid, data.meters) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let a = match first(fixed_grid, data, result.fixed.simultaneous) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = match first(grid, data, result.rolling.simultaneous) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let selected = match fields.get("at") {
    None => None
    Some(Number(t, ..)) =>
      match trace(grid, data, t.to_int()) {
        Ok(v) => Some(v)
        Err(e) => return Err(e)
      }
    _ => return Err("at 必须为候选起始分钟")
  }
  let events : Json = match fields.get("limit_w") {
    None => @json.null
    Some(Number(value, ..)) => {
      let limit = value.to_int()
      let f = match excursions(fixed_grid, data.meters, limit) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let r = match excursions(grid, data.meters, limit) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      { "limit_w": Json(limit), "fixed": Json(f), "rolling": Json(r) }
    }
    _ => return Err("limit_w 须为非负整数瓦")
  }
  Ok({
    "events": events,
    "grid": Json(grid),
    "source": Json(source),
    "fixed_layout": Json(fixed),
    "rolling_layout": Json(rolling),
    "result": Json(result),
    "first_fixed": nullable(a),
    "first_rolling": nullable(b),
    "selected": nullable(selected),
  })
}
