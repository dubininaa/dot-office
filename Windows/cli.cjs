'use strict'
const { Office, usage } = require('./store.cjs')
async function main(args) {
  if (!args.length || ['--help', '-h', 'help'].includes(args[0])) return process.stdout.write(usage)
  if (args.length === 1 && args[0] === '--json')
    args = JSON.parse(
      require('node:fs')
        .readFileSync(0, 'utf8')
        .replace(/^\uFEFF/, ''),
    )
  if (!Array.isArray(args)) throw Error('Нужен массив аргументов')
  const office = new Office()
  try {
    const result = args.length === 1 && args[0] === 'ping' ? await office.ping() : office.execute(args)
    process.stdout.write(JSON.stringify(result, null, 2) + '\n')
  } finally {
    office.close()
  }
}
main(process.argv.slice(2)).catch((e) => {
  console.error('Ошибка: ' + e.message)
  process.exitCode = 1
})
