///|
fn watts(data : Array[Int32?]) -> @meterpeak.Meter {
  { id: "A", unit: Watt, readings: data, }
}

///|
test "固定与滚动峰值不同，Wh 与 W 两种口径相等" {
  let g = grid()
  let m = watts([
    Some(0),
    Some(0),
    Some(12000),
    Some(12000),
    Some(12000),
    Some(0),
  ])
  let e : @meterpeak.Meter = {
    id: "A",
    unit: WattHour,
    readings: [Some(0), Some(0), Some(1000), Some(1000), Some(1000), Some(0)],
  }
  let r = @meterpeak.measure(g, m).unwrap()
  assert_true(r == @meterpeak.measure(g, e).unwrap())
  let p = r.peak.unwrap()
  assert_true(
    p.watt_minutes == 180000L && p.average_w == 12000.0 && p.starts == [10],
  )
  let b = @meterpeak.measure({ ..g, step: 15, }, m).unwrap().peak.unwrap()
  assert_true(b.average_w == 8000.0 && b.starts == [15])
}

///|
test "相同电量的并列峰值保留所有起点，零功率也有效" {
  let m = watts(Array::make(6, Some(0)))
  let r = @meterpeak.measure(grid(), m).unwrap()
  assert_true(r.peak.unwrap().starts == [0, 5, 10, 15] && r.valid == 4)
}

///|
test "读数不足、缺测、零值有三种不同结论" {
  let g = grid()
  let r = @meterpeak.measure(
    g,
    watts([Some(3), Some(9), None, Some(0), Some(0), Some(0)]),
  ).unwrap()
  assert_true(
    r.eligible == 4 && r.valid == 1 && r.peak.unwrap().average_w == 0.0,
  )
  let missing = @meterpeak.measure(g, watts(Array::make(6, None))).unwrap()
  assert_true(
    missing.eligible == 4 && missing.valid == 0 && missing.peak == None,
  )
  let short = @meterpeak.measure({ ..g, count: 1, }, watts([Some(1)])).unwrap()
  assert_true(short.eligible == 0 && short.peak == None)
}

///|
test "负值、超界、表名和长度都会检查，包括窗口外" {
  let m = watts(Array::make(6, Some(0)))
  for
    bad in [
      watts([None]),
      { ..m, id: " ", },
      watts([Some(-1), None, None, None, None, None]),
      watts([Some(1000000001), None, None, None, None, None]),
    ] {
    assert_true(@meterpeak.measure(grid(), bad) is Err(_))
  }
}

///|
test "高功率长窗口运算不溢出，按原始能量判定并列" {
  let g = { ..grid(), interval: 1, count: 1441, window: 1440, step: 1, }
  let m : @meterpeak.Meter = {
    id: "1",
    unit: WattHour,
    readings: Array::make(1441, Some(1000000000)),
  }
  m.readings[0] = Some(999999999)
  let p = @meterpeak.measure(g, m).unwrap().peak.unwrap()
  assert_true(p.watt_minutes == 86400000000000L && p.starts == [1])
}
