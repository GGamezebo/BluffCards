import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Client, DeployStage, Manager } from '../types'

// «Клиенты и деплой BluffCards» (/manager, alias /clients): starts and stops game clients through
// tools/run_clients.ps1 (each on its own guest account: --profile=p1..pN) and deploys to the test host.
const PANE = 'bluff-clients'
const TITLE = 'Клиенты и деплой BluffCards'
const MAX = 12
const initial: Manager = { count: 2, clients: [], busy: false, note: '', deploy: 'idle', deployLog: [] }
// Change the tag when Manager's fields change: an older stored value is then dropped.
const view = atom({ plugin: 'manager', key: 'view' } as const, initial, { shape: 'manager-2' })

// Project root: the nearest folder up from the session's working directory that holds project.godot
// (the session may sit in a subfolder, e.g. this mod's own).
let root = ''

async function findRoot($: EngineInterface, start: string): Promise<string> {
  let dir = start.replace(/[\\/]+$/, '')
  for (let i = 0; i < 12 && dir !== ''; i++) {
    try {
      if ((await $.fs.stat(`${dir}\\project.godot`)).kind === 'file') return dir
    } catch {
      // not here: go one folder up
    }
    const up = dir.replace(/[\\/][^\\/]*$/, '')
    if (up === dir) break
    dir = up
  }
  return start
}

function argv(...args: string[]): string[] {
  return script('run_clients.ps1', ...args)
}

// PowerShell in UTF-8 (its default console code page garbles non-ASCII text), args single-quoted.
function script(name: string, ...args: string[]): string[] {
  const quote = (text: string) => `'${text.replace(/'/g, "''")}'`
  const call = [`& ${quote(`${root}\\tools\\${name}`)}`, ...args.map(a => (a.startsWith('-') ? a : quote(a)))].join(' ')
  const command = `[Console]::OutputEncoding = [Text.Encoding]::UTF8; $ErrorActionPreference = 'Stop'; try { ${call}; exit [int]$LASTEXITCODE } catch { Write-Output "$_"; exit 1 }`
  return ['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', command]
}

// Reads the running clients ("<profile> <pid>" per line from -List).
async function refresh($: EngineInterface): Promise<void> {
  const ran = await $.process.run(argv('-List'), { cwd: root, timeoutMs: 30000 })
  const clients: Client[] = []
  for (const line of ran.stdout.split(/\r?\n/)) {
    const found = /^(\S+)\s+(\d+)$/.exec(line.trim())
    if (found?.[1] && found[2]) clients.push({ profile: found[1], pid: Number(found[2]) })
  }
  clients.sort((a, b) => a.profile.localeCompare(b.profile, undefined, { numeric: true }))
  await update($, view, v => ({ ...v, clients }))
}

// Runs the script once per step (each step = its arguments), stops at the first failure.
async function act($: EngineInterface, label: string, steps: string[][]): Promise<void> {
  await update($, view, v => ({ ...v, busy: true, note: `${label}…` }))
  let note = ''
  try {
    for (const step of steps) {
      const ran = await $.process.run(argv(...step), { cwd: root, timeoutMs: 60000 })
      if (ran.exitCode !== 0) {
        note = `Ошибка: ${(ran.stderr || ran.stdout).trim().split(/\r?\n/)[0]}`
        break
      }
    }
  } catch (error) {
    note = `Ошибка: ${String(error)}`
  }
  await update($, view, v => ({ ...v, note }))
  await refresh($)
  await update($, view, v => ({ ...v, busy: false }))
}

async function setDeploy($: EngineInterface, deploy: DeployStage): Promise<void> {
  await update($, view, v => ({ ...v, deploy }))
}

// tools/deploy_host.ps1: web export + Nakama module to the test host, restart if needed, health check.
async function deploy($: EngineInterface, dryRun: boolean): Promise<void> {
  await update($, view, (v): Manager => ({ ...v, deploy: 'running', deployLog: [dryRun ? 'Проверка без изменений на хосте…' : 'Сборка и выкладка…'] }))
  let stage: DeployStage = 'failed'
  let log: string[] = []
  try {
    const ran = await $.process.run(script('deploy_host.ps1', ...(dryRun ? ['-DryRun'] : [])), { cwd: root, timeoutMs: 600000 })
    log = `${ran.stdout}\n${ran.stderr}`.split(/\r?\n/).filter(line => line.trim() !== '')
    stage = ran.exitCode === 0 ? 'done' : 'failed'
  } catch (error) {
    log = [String(error)]
  }
  await update($, view, v => ({ ...v, deploy: stage, deployLog: log.slice(-14) }))
  void $.ui.toast(stage === 'done' ? (dryRun ? 'Проверка деплоя прошла' : 'Выложено на хост') : 'Деплой не удался')
}

async function setCount($: EngineInterface, count: number): Promise<void> {
  await update($, view, v => ({ ...v, count: Math.max(1, Math.min(MAX, count)) }))
}

async function openManagerPane($: EngineInterface): Promise<{ text: string }> {
  await $.ui.open({ id: PANE, title: TITLE })
  await refresh($)

  return { text: 'Панель клиентов и деплоя открыта.' }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    root = await findRoot($, e.cwd)
    await $.command.register({ name: 'manager', description: 'Открыть панель BluffCards: клиенты и деплой' })
    await $.command.register({ name: 'clients', description: 'То же, что /manager: панель клиентов и деплоя BluffCards' })
    void $.ui.open({ id: PANE, title: TITLE })
    void refresh($)

    return next(e)
  })

  // /manager and its older name /clients bring the clients and deploy pane back after it was closed.
  on('command.run', { command: 'manager' }, async $ => openManagerPane($))
  on('command.run', { command: 'clients' }, async $ => openManagerPane($))

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const v = await read($, view)
    const running = v.clients.length > 0

    return (
      <Box flexDirection="column" gap={1}>
        <Box flexDirection="row" gap={1} alignItems="center">
          <Text>Клиентов:</Text>
          <Button key="less" onPress={() => setCount($, v.count - 1)}>−</Button>
          <Text bold>{v.count}</Text>
          <Button key="more" onPress={() => setCount($, v.count + 1)}>+</Button>
        </Box>
        <Box flexDirection="row" gap={1}>
          <Button key="start" variant="primary" onPress={() => act($, 'Запуск', [['-Close'], ['-Count', String(v.count)]])}>
            {running ? `Перезапустить ${v.count}` : `Запустить ${v.count}`}
          </Button>
          <Button key="stop" onPress={() => act($, 'Остановка', [['-Close']])}>Остановить всех</Button>
          <Button key="refresh" onPress={() => refresh($)}>Обновить</Button>
        </Box>
        {v.note !== '' && <Text dimColor>{v.note}</Text>}
        <Text bold>Запущено: {v.clients.length}</Text>
        {!running && <Text dimColor>Клиенты не запущены.</Text>}
        {v.clients.map(c => (
          <Text key={c.profile}>
            {c.profile} <Text dimColor>pid {c.pid}</Text>
          </Text>
        ))}
        <Text bold>Тестовый хост</Text>
        <Text dimColor>Web-сборка и модуль Nakama на bluffcards.duckdns.org; Nakama перезапускается, если модуль изменился.</Text>
        {v.deploy === 'confirm' ? (
          <Box flexDirection="row" gap={1} alignItems="center">
            <Text>Выложить текущую версию?</Text>
            <Button key="deploy-yes" variant="primary" onPress={() => deploy($, false)}>Да, выложить</Button>
            <Button key="deploy-no" onPress={() => setDeploy($, 'idle')}>Отмена</Button>
          </Box>
        ) : v.deploy === 'running' ? (
          <Text>Идёт деплой… (несколько минут)</Text>
        ) : (
          <Box flexDirection="row" gap={1}>
            <Button key="deploy" variant="primary" onPress={() => setDeploy($, 'confirm')}>Deploy to host</Button>
            <Button key="deploy-dry" onPress={() => deploy($, true)}>Проверить (dry run)</Button>
          </Box>
        )}
        {v.deploy === 'done' && <Text color="green">Готово</Text>}
        {v.deploy === 'failed' && <Text color="red">Ошибка деплоя</Text>}
        {v.deployLog.map((line, i) => (
          <Text key={`log-${i}`} dimColor>{line}</Text>
        ))}
      </Box>
    )
  })
}
