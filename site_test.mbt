///|
fn two_meters() -> Array[@meterpeak.Meter] {
  [
    watts([Some(9000), Some(9000), Some(9000), Some(0), Some(0), Some(0)]),
    {
      id: "B",
      unit: WattHour,
      readings: [Some(0), Some(0), Some(0), Some(500), Some(500), Some(500)],
    },
  ]
}

///|
test "分表分别出现的峰值不能当成站点需量" {
  let feeds = two_meters()
  let r = @meterpeak.audit(grid(), feeds).unwrap()
  let p = r.simultaneous.peak.unwrap()
  assert_true(p.average_w == 9000.0 && p.starts == [0])
  assert_true(r.separate_total_wm == Some(225000L))
  assert_true(r.meters[0].at_site_peak_wm == Some(135000L))
  assert_true(r.meters[1].at_site_peak_wm == Some(0L))
  assert_true(r.meters[1].summary.peak.unwrap().average_w == 6000.0)
  assert_true(
    @meterpeak.audit(grid(), [feeds[1], feeds[0]]).unwrap().simultaneous ==
    r.simultaneous,
  )
}

///|
test "分表都有峰值但同时覆盖为空" {
  let feeds = two_meters()
  feeds[0].readings[3] = None
  feeds[1].readings[2] = None
  let r = @meterpeak.audit(grid(), feeds).unwrap()
  assert_true(r.separate_total_wm == Some(225000L))
  assert_true(r.simultaneous.valid == 0 && r.simultaneous.peak == None)
  assert_true(
    r.meters[0].at_site_peak_wm == None && r.meters[1].at_site_peak_wm == None,
  )
}

///|
test "任何一表完全缺测时不报告分表峰值总和" {
  let feeds = two_meters()
  let r = @meterpeak.audit(grid(), [watts(Array::make(6, None)), feeds[1]]).unwrap()
  assert_true(r.separate_total_wm == None && r.simultaneous.peak == None)
}

///|
test "计量表不能为空或重复" {
  let a = two_meters()[0]
  assert_true(@meterpeak.audit(grid(), []) is Err(_))
  assert_true(@meterpeak.audit(grid(), [a, a]) is Err(_))
}

///|
test "窗口有相同峰值时，各表贡献都取自第一个同时峰值" {
  let pair = two_meters()
  pair[0].readings[0] = Some(6000)
  pair[0].readings[1] = Some(6000)
  pair[0].readings[2] = Some(6000)
  let r = @meterpeak.audit(grid(), pair).unwrap()
  assert_true(r.simultaneous.peak.unwrap().starts == [0, 5, 10, 15])
  assert_true(
    r.meters[0].at_site_peak_wm == Some(90000L) &&
    r.meters[1].at_site_peak_wm == Some(0L),
  )
}
