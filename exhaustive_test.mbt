///|
test "穷举六个时段的缺读、零负荷和非零负荷，与逐窗重算一致" {
  for code in 0..<729 {
    let mut x = code
    let values = []
    for _ in 0..<6 {
      values.push(
        match x % 3 {
          0 => None
          1 => Some(0)
          _ => Some(101)
        },
      )
      x = x / 3
    }
    for phase in [0, 5, 10] {
      let g = { ..grid(), step: 15, anchor: phase, }
      let r = @meterpeak.measure(g, watts(values)).unwrap()
      let mut valid = 0
      let mut best = -1
      let starts = []
      for i in 0..<4 {
        if (i * 5 - phase) % 15 != 0 {
          continue
        }
        if (values[i], values[i + 1], values[i + 2])
          is (Some(a), Some(b), Some(c)) {
          valid += 1
          let power = a + b + c
          if power > best {
            best = power
            starts.clear()
          }
          if power == best {
            starts.push(5 * i)
          }
        }
      }
      assert_true(r.valid == valid)
      if valid == 0 {
        assert_true(r.peak == None)
      } else {
        let p = r.peak.unwrap()
        assert_true(
          p.starts == starts && p.watt_minutes == (best * 5).to_int64(),
        )
      }
    }
  }
}
