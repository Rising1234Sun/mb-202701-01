///|
test "完整数据给出同锚点固定和滚动口径之差" {
  let g = grid()
  let meter = watts([
    Some(0),
    Some(0),
    Some(12000),
    Some(12000),
    Some(12000),
    Some(0),
  ])
  let q = @meterpeak.compare(g, [meter]).unwrap()
  assert_true(q.fixed.simultaneous.peak.unwrap().starts == [15])
  assert_true(q.rolling.simultaneous.peak.unwrap().starts == [10])
  assert_true(q.delta_wm == Some(60000L) && q.gaps == [])
}

///|
test "按表合并连续缺口，缺读造成有效窗口不足时不推断差额" {
  let a = watts([Some(0), None, None, Some(0), Some(1), Some(2)])
  let b : @meterpeak.Meter = {
    id: "B",
    unit: Watt,
    readings: [None, None, Some(6), Some(1), Some(0), Some(2)],
  }
  let q = @meterpeak.compare({ ..grid(), start: 60, }, [a, b]).unwrap()
  assert_true(
    q.gaps ==
    [{ id: "A", start: 65, stop: 75, }, { id: "B", start: 60, stop: 70, }],
  )
  assert_true(q.delta_wm == None && q.fixed.simultaneous.valid == 1)
  assert_true(q.rolling.simultaneous.valid == 1)
}

///|
test "相同的步长给出相同结果，任意完整窗口不存在时不报差值" {
  let g = { ..grid(), step: 15, }
  let pair = two_meters()
  let r = @meterpeak.compare(g, pair).unwrap()
  assert_true(r.fixed == r.rolling && r.delta_wm == Some(0L))
  let short = @meterpeak.compare({ ..g, start: 5, count: 3, }, [
    watts([Some(1), Some(2), Some(3)]),
  ]).unwrap()
  assert_true(short.delta_wm == None)
}

///|
test "缺测连续延伸到输入末端" {
  let r = @meterpeak.compare(grid(), [
    watts([Some(2), None, Some(80), None, None, None]),
  ]).unwrap()
  assert_true(
    r.gaps ==
    [{ id: "A", start: 5, stop: 10, }, { id: "A", start: 15, stop: 30, }],
  )
  assert_true(r.rolling.simultaneous.peak == None)
}
