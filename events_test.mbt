///|
test "连续超过需量阈值的窗口形成一条记录，以最早最高窗作为证据" {
  let m = watts([Some(0), Some(30), Some(30), Some(30), Some(30), Some(0)])
  let events = @meterpeak.excursions(grid(), [m], 20).unwrap()
  assert_true(
    events ==
    [{ start: 5, stop: 25, windows: 2, worst_start: 5, max_excess_wm: 150L, }],
  )
  assert_true(@meterpeak.excursions(grid(), [m], 30).unwrap() == [])
}

///|
test "缺测窗不能把两次超过阈值连成一次" {
  let g = { ..grid(), count: 7, }
  let m = watts([
    Some(10),
    Some(10),
    Some(10),
    None,
    Some(20),
    Some(20),
    Some(20),
  ])
  let events = @meterpeak.excursions(g, [m], 9).unwrap()
  assert_true(
    events.length() == 2 && events[0].stop == 15 && events[1].start == 20,
  )
  assert_true(@meterpeak.excursions(g, [m], -1) is Err(_))
}

///|
test "输入报告允许指定 W 阈值，分别列出两套计量口径的超限窗口" {
  let r = @meterpeak.report(
    (
      #|{"grid":{"start":0,"count":6,"interval":5,"window":15,"step":5,"anchor":0},"meters":[{"id":"甲","unit":"W","readings":[0,0,12000,12000,12000,0]}],"limit_w":8000}
    ),
  ).unwrap()
  assert_true(
    r
    is {
      "events": {
        "fixed": [],
        "rolling": [{ "start": 10, "stop": 25, "max_excess_wm": "60000", .. }],
        ..
      },
      ..
    },
  )
}
