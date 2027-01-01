///|
fn grid() -> @meterpeak.Grid {
  { start: 0, count: 6, interval: 5, window: 15, step: 5, anchor: 0, }
}

///|
test "六个五分钟读数覆盖四个滚动窗口" {
  let v = grid().layout().unwrap()
  assert_true(v.offset == 0 && v.size == 3 && v.stride == 1)
  assert_true(v.windows == 4 && v.unused_tail == 0)
}

///|
test "锚点在数据起点之前或之后都按相同相位对齐" {
  let a = { ..grid(), start: 5, step: 15, count: 7, }
  let b = { ..a, anchor: 60, }
  let r = a.layout().unwrap()
  assert_true(a.layout() == b.layout())
  assert_true(r.offset == 2 && r.windows == 1 && r.unused_tail == 2)
}

///|
test "不够一个完整窗口时不会外推读数" {
  let a = { ..grid(), count: 2, }
  let l = a.layout().unwrap()
  assert_true(l.windows == 0 && l.unused_tail == 2)
}

///|
test "拒绝格点错位、无效单位、溢出和非整分窗口" {
  let g = grid()
  for
    bad in [
      { ..g, start: -1, },
      { ..g, count: 0, },
      { ..g, anchor: 4, },
      { ..g, anchor: -1, },
      { ..g, step: 10, },
      { ..g, step: 0, },
      { ..g, window: 7, },
      { ..g, window: 0, },
      { ..g, interval: 0, },
      { ..g, start: 2147483645, },
      { ..g, count: 1000001, },
    ] {
    assert_true(bad.layout() is Err(_))
  }
}
