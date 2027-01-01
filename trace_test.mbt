///|
test "回查乱序两路表计的窗口和原始行号" {
  let t = csv("0,A,W,5\n5,B,Wh,1\n10,A,W,5\n5,A,W,5\n10,B,Wh,1\n0,B,Wh,1")
  let d = @meterpeak.read_csv(grid(), ["A", "B"], t).unwrap()
  let w = @meterpeak.trace(grid(), d, 0).unwrap()
  assert_true(w.start == 0 && w.stop == 15 && w.average_w == Some(17.0))
  assert_true(w.sources[0].lines == [Some(2), Some(5), Some(4)])
  assert_true(w.sources[1].lines == [Some(7), Some(3), Some(6)])
  assert_true(w.sources[1].watt_minutes == Some(180L))
}

///|
test "回查时区分漏行和空单元格，同时保留完整分表" {
  let t = csv("0,A,Wh,1\n5,A,Wh,\n0,B,W,7\n5,B,W,7\n10,B,W,7")
  let d = @meterpeak.read_csv(grid(), ["A", "B"], t).unwrap()
  let w = @meterpeak.trace(grid(), d, 0).unwrap()
  assert_true(w.average_w == None && w.sources[0].missing == [5, 10])
  assert_true(w.sources[0].lines == [Some(2), Some(3), None])
  assert_true(
    w.sources[0].watt_minutes == None && w.sources[1].watt_minutes == Some(105L),
  )
}

///|
test "拒绝越界、未对齐或来源形状无效的请求" {
  let d = @meterpeak.read_csv(grid(), ["A"], csv("0,A,W,5")).unwrap()
  for t in [-1, 1, 20, 2147483647] {
    assert_true(@meterpeak.trace(grid(), d, t) is Err(_))
  }
  assert_true(@meterpeak.trace(grid(), { ..d, lines: [], }, 0) is Err(_))
}

///|
test "不能把已导入的同一批行平移到其他日期" {
  let d = @meterpeak.read_csv(grid(), ["A"], csv("0,A,W,5")).unwrap()
  assert_true(@meterpeak.trace({ ..grid(), start: 60, }, d, 60) is Err(_))
  assert_true(@meterpeak.trace({ ..grid(), interval: 1, }, d, 0) is Err(_))
}

///|
test "库调用方改动行数组后不会把空来源当成实测数据" {
  let d = @meterpeak.read_csv(grid(), ["A"], csv("0,A,W,5")).unwrap()
  d.lines[0][0] = None
  assert_true(@meterpeak.trace(grid(), d, 0) is Err(_))
}
