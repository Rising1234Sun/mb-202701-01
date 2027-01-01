// 文件层只读本机输入。解析、校验和计算全部交给 MoonBit。
'use strict'
const fs = require('node:fs')
const { TextDecoder } = require('node:util')
function read(file, limit) {
  const info = fs.statSync(file)
  if (!info.isFile() || info.size > limit) throw Error('文件不是普通文件或超过大小限制')
  return new TextDecoder('utf-8', { fatal: true }).decode(fs.readFileSync(file))
}
try {
  const args = process.argv.slice(2)
  if (args.length < 1 || args.length > 2) throw Error('用法：node report.cjs 输入.json [读数.csv]')
  const api = require('./_build/js/release/build/bridge/bridge.js')
  const input = read(args[0], 64000000)
  const result = args.length === 2 ? api.metercsv(input, read(args[1], 64000000)) : api.meterpeak(input)
  if (JSON.parse(result).error !== undefined) process.exitCode = 2
  process.stdout.write(result + '\n')
} catch (e) {
  const detail = e.code === 'MODULE_NOT_FOUND' ? '请先运行 moon build --target js --release bridge' : e.message
  process.stderr.write(JSON.stringify({error: detail}) + '\n')
  process.exitCode = 2
}
