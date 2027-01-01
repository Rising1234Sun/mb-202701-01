///|
fn csv(rows : String) -> String {
  "minute,meter,unit,value\n" + rows
}

///|
test "乱序行按表和时间定位，空读数保留原行" {
  let data = "\uFEFFminute,meter,unit,value\r\n5,东,W,3\r\n\r\n0,西,Wh,0\r\n0,东,W,\r\n15,东,W,2\r\n"
  let r = @meterpeak.read_csv(grid(), ["西", "东"], data).unwrap()
  assert_true(r.meters[0].id == "西" && r.meters[0].unit == WattHour)
  assert_true(
    r.meters[1].readings == [None, Some(3), None, Some(2), None, None],
  )
  assert_true(r.lines[1] == [Some(5), Some(2), None, Some(6), None, None])
  assert_true(r.lines[0][0] == Some(4))
}

///|
test "重复、冲突、重复空读数均说明两行行号" {
  for data in ["0,A,W,0\n0,A,W,0", "0,A,W,7\n0,A,W,0", "0,A,W,\n0,A,W,"] {
    match @meterpeak.read_csv(grid(), ["A"], csv(data)) {
      Ok(_) => fail("不应接受重复时间")
      Err(e) => assert_true(e.contains("第 2 行") && e.contains("第 3 行"))
    }
  }
}

///|
test "拒绝非整数、越界、错位、额外字段和单位变化" {
  for
    data in [
      "-1,A,W,3", "1,A,W,3", "30,A,W,3", "25,A,w,1", "25,A,W,1\n5,A,Wh,2", "5,A,W,3.0",
      "5,A,W,2,", "5,A,W,1000000001", "5,A,W,2147483648", "2147483648,A,W,0", "5,A,W,１",
      "5,B,W,3", "0,A,W,-5", "5,A,W,1e2", "5,\"A\",W,3",
    ] {
    assert_true(@meterpeak.read_csv(grid(), ["A"], csv(data)) is Err(_))
  }
}

///|
test "不漏掉整张表，不擅自猜测列名" {
  let g = grid()
  assert_true(@meterpeak.read_csv(g, ["A", "B"], csv("0,A,W,100")) is Err(_))
  assert_true(@meterpeak.read_csv(g, ["A", "A"], csv("0,A,W,100")) is Err(_))
  assert_true(
    @meterpeak.read_csv(g, ["A"], "time,meter,unit,value\n0,A,W,100") is Err(_),
  )
}
