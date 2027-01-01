# meterpeak

用电最高的 15 分钟从几点开始？两块电表是否同时达到峰值？这个 MoonBit 库从等间隔的功率或电量记录复核最大需量，给出并列窗口、各表贡献、超限时段和原始行号。只使用标准库，支持离线运行。

[Mooncakes 0.1.0](https://mooncakes.io/docs/Rising1234Sun/meterpeak) · [同版源码与示例](https://github.com/Rising1234Sun/mb-202701-01/tree/v0.1.0)

## 先试 30 分钟真实数据

![15 分钟窗口，固定峰值 7.4927 kW，滚动峰值 7.7148 kW](https://raw.githubusercontent.com/Rising1234Sun/mb-202701-01/v0.1.0/examples/intervals.svg)

克隆源码后在模块根目录运行。`moon run` 不带参数会演示一组构造数据。用 Node.js 读取大文件时只需先构建一次 JS 接口。

```sh
moon run cmd/main
moon build --target js --release bridge
node report.cjs examples/half-hour.json examples/half-hour.csv
```

样本来自 [UCI 235](https://doi.org/10.24432/C58K54)。时间按当天零点起算，20:30 对应第 1230 分钟。两种方式均计算区间内平均有功功率。

| 口径 | 最高窗口 | 平均功率 | 高于示例阈值 7500 W 的窗口数 |
|---|---|---:|---:|
| 固定，每 15 分钟计算 | 20:30 至 20:45 | 7492.67 W | 0 |
| 滚动，每 5 分钟计算 | 20:35 至 20:50 | 7714.80 W | 2 |

查看 `first_rolling.sources[0].lines` 可以定位原始 CSV 第 7 至 21 行。`events.rolling` 将相邻的两个超限窗口归为一段，覆盖 20:35 至 20:55，最高窗从 20:35 开始。不能将两个重叠窗口的超额当成独立用电量相加。

## 接入 MoonBit

在自己的模块中执行 `moon add Rising1234Sun/meterpeak@0.1.0`，在 `moon.pkg` 的 import 中添加 `"Rising1234Sun/meterpeak"`。

```mbt check
test "找到跨界峰值" {
  let g : @meterpeak.Grid = {
    start: 0, count: 6, interval: 5, window: 15, step: 5, anchor: 0,
  }
  let m : @meterpeak.Meter = {
    id: "车间", unit: Watt,
    readings: [Some(0), Some(0), Some(12000), Some(12000), Some(12000), Some(0)],
  }
  let r = @meterpeak.compare(g, [m]).unwrap()
  assert_true(r.fixed.simultaneous.peak.unwrap().average_w == 8000.0)
  assert_true(r.rolling.simultaneous.peak.unwrap().starts == [10])
  let events = @meterpeak.excursions(g, [m], 8000).unwrap()
  assert_true(events[0].stop == 25)
}
```

示例数据固定且已验证。导入外部数据时应处理 `Err(message)` 和无有效峰值的 `None`。

## 两种输入

1. 用 `node report.cjs examples/limit.json` 读完整的 JSON，或在 POSIX shell 中运行 `moon run cmd/main -- "$(cat examples/limit.json)"`。`meters` 中每张表的 `readings` 依时间排序，数组中的 `null` 代表缺测，来源行号按各自数组从 1 编号。
2. 用 `node report.cjs examples/site.json examples/site.csv` 读配置和原始 CSV。也可把 CSV 原文放入配置的 `csv` 字符串。`ids` 列出必须出现的表名。空值和漏行都记作缺测，空值保留原行号，漏行没有行号。行序任意，重复时刻、清单外表计、整表缺失、单位中途变化均返回错误。

CSV 为 UTF-8 的四列子集，表头固定为 `minute,meter,unit,value`。支持文件头 BOM、LF 和 CRLF，忽略数据区空行，去除字段两侧空白。不接受带引号、内含逗号或跨行的字段。`value` 是非负整数，`W` 表示区间平均功率，`Wh` 表示该区间内消耗的电量。累计表底、双向电流和瞬间读数不能直接混入。

## 如何读报告

| 输入或结果 | 意义 |
|---|---|
| `grid.start`、`count`、`interval` | 统一时基下第一段的起始分钟、段数、每段分钟数。区间左闭右开 |
| `window`、`step`、`anchor` | 窗口长度、滚动更新步长、对齐基准分钟。固定窗口的步长等于窗长，二者共用基准 |
| `fixed_layout`、`rolling_layout` | `offset` 和 `unused_tail` 是首尾未参与窗口的采样段数。只统计完全落在输入范围内的候选窗口 |
| `result.fixed`、`result.rolling` | `simultaneous` 统计同一时段的合计。`eligible` 为候选数，`valid` 为没有任何缺读的窗口数，`peak.starts` 保留全部并列起点 |
| `meters`、`separate_total_wm` | 各表摘要和各自峰值能量之和。`at_site_peak_wm` 为最早站点峰值时该表的贡献 |
| `result.gaps`、`delta_wm` | 缺测区间按表合并。只有两组窗口均存在且候选都有效时才提供滚动减固定的差值 |
| `first_fixed`、`first_rolling`、`selected` | 首个最高窗口和指定 `at` 的证据。`at` 须为某个滚动窗口起始分钟。`sources` 列出行号和缺读分钟 |
| `events` | 指定非负整数 `limit_w` 后生成。严格高于才计入。缺读或未超限打断连续段，`worst_start` 标识段内最早最高窗 |

`node report.cjs examples/gaps.json` 演示缺测。没有可用窗口时不输出 `peak`，只要存在无效窗口，就不能据已知峰值推断遗漏时段的实际峰值。可选结构字段缺失或值为 `null` 均表示无法计算。`site.csv` 中分表分别最高为 9 kW 和 6 kW，同时峰值为 9 kW。

库入口包括 `measure`、`audit`、`compare`、`read_csv`、`trace`、`excursions` 和 `report`。回查时请保持原有导入数据与行索引不变。`watt_minutes` 和 `_wm` 字段使用整数瓦分，JSON 中用十进制字符串保存，除以窗口分钟数可还原平均 W。文件和命令行遇到输入错误返回非零退出码及 `error`。

## 范围和复现

- 月份、时区、夏令时和跨日换算由调用方统一处理。时间及区间终点在 0 至 2147483647 分钟内。窗长 1 至 1440 分钟，步长整除窗长，采样间隔整除步长，锚点需落在同一采样格上。
- 最多 512 张表，总采样槽数不超过一百万，单值上限 1000000000。JSON 数值使用非负十进制整数，禁止重复键、小数与科学计数法。文件层每个文件最多 64000000 字节。并列峰值及大量缺测会增加输出体积。
- 本工具不推断费率、需量合同、设备故障或缺测能量。超限区间表示多个窗口的覆盖范围，无法证明每一分钟都超限。
- 使用 MoonBit 1.0.0-rc3 与 Node.js 22 以上。可执行 `moon check --target all --deny-warn`、`moon build --target all`、`moon test --target all`、`moon test --target all --release`。核心测试穷举了六个时段中缺测、零值与有负荷的组合。
- 计量口径参考[施耐德电表手册](https://productinfo.se.com/pm5100/viewer?docidentity=BlockIntervalDemand-4C7F49A4&extension=xml&lang=en&manualidentity=UserManualPowerLogicSeriesEAV15105--D1F832BE)，独立编写 MoonBit 代码。代码和说明采用 [Apache-2.0](LICENSE)。实测样例及图表数据按 [CC BY 4.0，来源与修改记录](examples/SOURCES.md) 使用。开发、测试与文档使用 AI 辅助。
