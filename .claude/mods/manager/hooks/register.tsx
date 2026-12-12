import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Client, DeployStage, Manager, ServerPane, Setting, Target } from '../types'

// Two panes over the project's PowerShell tools (tools/*.ps1):
// «Клиенты и деплой BluffCards» (/manager, alias /clients) starts and stops game clients
// (run_clients.ps1, each on its own guest account: --profile=p1..pN) and deploys to the test host
// (deploy_host.ps1);
// «Сервер BluffCards» reads and changes the live server settings (server_settings.ps1) and opens
// the host: Nakama console through an ssh tunnel, a host shell, the Nakama container (host_access.ps1).
// Every action shows the commands it ran and their output (the scripts print theirs as "> ...").
const PANE = 'bluff-clients'
const TITLE = 'Клиенты и деплой BluffCards'
const SERVER_PANE = 'bluff-server'
const SERVER_TITLE = 'Сервер BluffCards'
const HOST_NAME = 'bluffcards.duckdns.org'
const MAX = 12
const LOG_LINES = 18
const initial: Manager = { count: 2, clients: [], busy: false, note: '', deploy: 'idle', deployLog: [], log: [] }
// Change a tag when its type's fields change: an older stored value is then dropped.
const view = atom({ plugin: 'manager', key: 'view' } as const, initial, { shape: 'manager-3' })
const serverInitial: ServerPane = {
  target: 'host', settings: [], loadedFrom: '', loadedAt: '', drafts: {}, confirm: 'none',
  busy: false, note: '', noteBad: false, tunnel: '', log: [],
}
// server-2: the pane opens on the host (the local Nakama is often not running).
const server = atom({ plugin: 'manager', key: 'server' } as const, serverInitial, { shape: 'server-2' })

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

// PowerShell in UTF-8 (its default console code page garbles non-ASCII text), args single-quoted.
function script(name: string, ...args: string[]): string[] {
  const quote = (text: string) => `'${text.replace(/'/g, "''")}'`
  const call = [`& ${quote(`${root}\\tools\\${name}`)}`, ...args.map(a => (a.startsWith('-') ? a : quote(a)))].join(' ')
  const command = `[Console]::OutputEncoding = [Text.Encoding]::UTF8; $ErrorActionPreference = 'Stop'; try { ${call}; exit [int]$LASTEXITCODE } catch { Write-Output "$_"; exit 1 }`
  return ['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', command]
}

/** A finished script call: its exit code, its output lines, the call as the log shows it. */
type Ran = { code: number; lines: string[]; command: string }

async function run($: EngineInterface, name: string, args: string[], timeoutMs = 60000): Promise<Ran> {
  const shown = args.map(a => (a.startsWith('-') || /^[\w.=,]+$/.test(a) ? a : `'${a}'`))
  const command = [`tools\\${name}`, ...shown].join(' ')
  try {
    const ran = await $.process.run(script(name, ...args), { cwd: root, timeoutMs })
    const lines = `${ran.stdout}\n${ran.stderr}`.split(/\r?\n/).filter(line => line.trim() !== '')
    return { code: ran.exitCode, lines, command }
  } catch (error) {
    return { code: 1, lines: [String(error)], command }
  }
}

// The action's head (its name and first call) stays; a long output keeps its end.
function trimLog(lines: string[]): string[] {
  return lines.length <= LOG_LINES ? lines : [...lines.slice(0, 2), '…', ...lines.slice(-(LOG_LINES - 3))]
}

function clock(): string {
  return new Date().toTimeString().slice(0, 5)
}

// ---------------------------------------------------------------- clients pane

// Reads the running clients ("<profile> <pid>" per line from -List).
async function refresh($: EngineInterface): Promise<void> {
  const ran = await run($, 'run_clients.ps1', ['-List'], 30000)
  const clients: Client[] = []
  for (const line of ran.lines) {
    const found = /^(\S+)\s+(\d+)$/.exec(line.trim())
    if (found?.[1] && found[2]) clients.push({ profile: found[1], pid: Number(found[2]) })
  }
  clients.sort((a, b) => a.profile.localeCompare(b.profile, undefined, { numeric: true }))
  await update($, view, v => ({ ...v, clients }))
}

// Runs the script once per step (each step = its arguments), stops at the first failure.
async function act($: EngineInterface, label: string, steps: string[][]): Promise<void> {
  if ((await read($, view)).busy) return
  await update($, view, v => ({ ...v, busy: true, note: `${label}…` }))
  let note = ''
  const log = [`▶ ${label} · ${clock()}`]
  for (const step of steps) {
    const ran = await run($, 'run_clients.ps1', step)
    log.push(`$ ${ran.command}`, ...ran.lines)
    if (ran.code !== 0) {
      note = `Ошибка: ${ran.lines[0] ?? `код ${ran.code}`}`
      break
    }
  }
  await update($, view, v => ({ ...v, note, log: trimLog(log) }))
  await refresh($)
  await update($, view, v => ({ ...v, busy: false }))
}

async function setDeploy($: EngineInterface, deploy: DeployStage): Promise<void> {
  await update($, view, v => ({ ...v, deploy }))
}

// tools/deploy_host.ps1: web export + Nakama module to the test host, restart if needed, health check.
async function deploy($: EngineInterface, dryRun: boolean): Promise<void> {
  await update($, view, (v): Manager => ({ ...v, deploy: 'running', deployLog: [dryRun ? 'Проверка без изменений на хосте…' : 'Сборка и выкладка…'] }))
  const ran = await run($, 'deploy_host.ps1', dryRun ? ['-DryRun'] : [], 600000)
  const stage: DeployStage = ran.code === 0 ? 'done' : 'failed'
  await update($, view, v => ({ ...v, deploy: stage, deployLog: trimLog([`▶ ${dryRun ? 'Dry run' : 'Deploy'} · ${clock()}`, `$ ${ran.command}`, ...ran.lines]) }))
  void $.ui.toast(stage === 'done' ? (dryRun ? 'Проверка деплоя прошла' : 'Выложено на хост') : 'Деплой не удался')
}

async function setCount($: EngineInterface, count: number): Promise<void> {
  await update($, view, v => ({ ...v, count: Math.max(1, Math.min(MAX, count)) }))
}

// ---------------------------------------------------------------- server pane

/** The answer of server_settings.ps1 -Json: its last line. */
function answerOf(ran: Ran): any {
  const last = ran.lines[ran.lines.length - 1] ?? ''
  if (!last.startsWith('{')) return null
  try {
    return JSON.parse(last)
  } catch {
    return null
  }
}

function settingLabel(settings: Setting[], key: string): string {
  return settings.find(s => s.key === key)?.label ?? key
}

function errorText(answer: any, ran: Ran, s: ServerPane): string {
  if (!answer) return `Ошибка: ${ran.lines[ran.lines.length - 1] ?? `код ${ran.code}`}`
  const field = s.settings.find(x => x.key === answer.key)
  const label = settingLabel(s.settings, answer.key ?? '')
  switch (answer.error) {
    case 'unreachable':
      return s.target === 'local' ? 'Локальный Nakama не отвечает: запущен ли Docker (cd server; docker compose up -d)?' : 'Nakama на хосте не отвечает.'
    case 'rpc_missing':
      return 'На сервере старый модуль без настроек: выложи модуль (локально — npm run build и docker compose restart nakama; хост — Deploy to host).'
    case 'bad_http_key':
      return 'Nakama отклонил http_key из .env.'
    case 'ssh_failed':
      return `SSH не подключился: ${answer.detail ?? ''}`
    case 'out_of_range':
      return field ? `${label}: вне границ ${field.min}–${field.max}.` : `${label}: вне границ.`
    case 'not_integer':
      return `${label}: нужно целое число.`
    case 'not_number':
      return `${label}: нужно число.`
    case 'min_over_max':
      return `${label}: «от» больше «до».`
    case 'unknown_key':
      return `Сервер не знает настройку ${answer.key}.`
    default:
      return `Ошибка: ${answer.error} ${answer.detail ?? ''}`.trim()
  }
}

// One call of server_settings.ps1 for the pane's target; a good answer replaces the settings and drops the edits.
async function settingsCall($: EngineInterface, label: string, args: string[]): Promise<void> {
  const s = await read($, server)
  if (s.busy) return
  const target = s.target
  await update($, server, (v): ServerPane => ({ ...v, busy: true, confirm: 'none', note: `${label}…`, noteBad: false }))
  const ran = await run($, 'server_settings.ps1', ['-Target', target, ...args, '-Json'])
  const answer = answerOf(ran)
  const shown = ran.lines.filter(line => !line.startsWith('{'))
  if (answer && Array.isArray(answer.settings)) {
    const settings = answer.settings as Setting[]
    const changed = settings.filter(x => x.override !== null).length
    const ignored: string[] = Array.isArray(answer.ignored) ? answer.ignored : []
    const log = [`▶ ${label} · ${clock()}`, `$ ${ran.command}`, ...shown, `← ${settings.length} настроек, изменено от умолчаний: ${changed}`]
    const extra = ignored.length > 0 ? ` Пропущены неверные значения: ${ignored.join(', ')}.` : ''
    await update($, server, (v): ServerPane => ({
      ...v, settings, loadedFrom: target, loadedAt: clock(), drafts: {}, busy: false,
      note: `${label}: готово.${extra}`, noteBad: ignored.length > 0, log: trimLog(log),
    }))
    return
  }
  const note = errorText(answer, ran, s)
  const log = [`▶ ${label} · ${clock()}`, `$ ${ran.command}`, ...shown, `← ${answer ? answer.error : `код ${ran.code}`}`]
  await update($, server, (v): ServerPane => ({
    ...v, busy: false, note, noteBad: true, log: trimLog(log),
    ...(v.loadedFrom !== target ? { settings: [], loadedFrom: '' as const } : {}),
  }))
}

async function load($: EngineInterface): Promise<void> {
  await settingsCall($, 'Загрузка настроек', [])
}

async function setTarget($: EngineInterface, value: string): Promise<void> {
  const target: Target = value === 'host' ? 'host' : 'local'
  await update($, server, (v): ServerPane => ({ ...v, target, settings: [], loadedFrom: '', drafts: {}, confirm: 'none', note: '', noteBad: false }))
  await load($)
}

async function setDraft($: EngineInterface, key: string, text: string): Promise<void> {
  await update($, server, (v): ServerPane => ({ ...v, drafts: { ...v.drafts, [key]: text }, confirm: 'none' }))
}

/** The edits that change a value ("key=number"), or the first text that is not a number. */
function pending(s: ServerPane): { set: string[]; bad: string } {
  const set: string[] = []
  for (const x of s.settings) {
    const text = s.drafts[x.key]
    if (text === undefined) continue
    const t = text.trim().replace(',', '.')
    if (!/^-?\d+(\.\d+)?$/.test(t)) return { set, bad: `${x.label}: «${text}» — не число.` }
    if (Number(t) !== x.value) set.push(`${x.key}=${t}`)
  }
  return { set, bad: '' }
}

async function apply($: EngineInterface, confirmed: boolean): Promise<void> {
  const s = await read($, server)
  const p = pending(s)
  if (p.bad) {
    await update($, server, (v): ServerPane => ({ ...v, note: p.bad, noteBad: true }))
    return
  }
  if (p.set.length === 0) {
    await update($, server, (v): ServerPane => ({ ...v, drafts: {}, note: 'Изменений нет.', noteBad: false }))
    return
  }
  if (s.target === 'host' && !confirmed) {
    await update($, server, (v): ServerPane => ({ ...v, confirm: 'apply' }))
    return
  }
  await settingsCall($, `Применить ${p.set.length}`, ['-Set', p.set.join(',')])
}

async function resetAll($: EngineInterface, confirmed: boolean): Promise<void> {
  if (!confirmed) {
    await update($, server, (v): ServerPane => ({ ...v, confirm: 'reset' }))
    return
  }
  await settingsCall($, 'Сброс к умолчаниям', ['-Reset', 'all'])
}

async function cancel($: EngineInterface): Promise<void> {
  await update($, server, (v): ServerPane => ({ ...v, confirm: 'none' }))
}

// "tunnel up <pid> <port>" / "tunnel down" from host_access.ps1 -Status.
async function readTunnel($: EngineInterface): Promise<string> {
  const ran = await run($, 'host_access.ps1', ['-Status'], 15000)
  return ran.lines.find(line => line.startsWith('tunnel ')) ?? ''
}

async function hostAction($: EngineInterface, label: string, args: string[]): Promise<void> {
  if ((await read($, server)).busy) return
  await update($, server, (v): ServerPane => ({ ...v, busy: true, note: `${label}…`, noteBad: false }))
  const ran = await run($, 'host_access.ps1', args, 60000)
  const tunnel = await readTunnel($)
  const ok = ran.code === 0
  const note = ok ? `${label}: готово.` : `${label}: ${ran.lines[ran.lines.length - 1] ?? `код ${ran.code}`}`
  const log = [`▶ ${label} · ${clock()}`, `$ ${ran.command}`, ...ran.lines]
  await update($, server, (v): ServerPane => ({ ...v, busy: false, tunnel, note, noteBad: !ok, log: trimLog(log) }))
}

async function openServerPane($: EngineInterface): Promise<void> {
  await $.ui.open({ id: SERVER_PANE, title: SERVER_TITLE })
  const tunnel = await readTunnel($)
  await update($, server, (v): ServerPane => ({ ...v, tunnel, busy: false }))
  const s = await read($, server)
  if (s.loadedFrom !== s.target) await load($)
}

function fmt(n: number): string {
  return String(n)
}

/** The − / + step of a setting: about 1/40 of its range, rounded to 1, 2 or 5 × 10^k. */
function stepOf(x: Setting): number {
  const raw = (x.max - x.min) / 40
  let nice = 1
  if (raw > 0) {
    const pow = 10 ** Math.floor(Math.log10(raw))
    nice = ([1, 2, 5, 10].map(m => m * pow).find(m => m >= raw) ?? 10 * pow)
  }
  return x.int ? Math.max(1, Math.round(nice)) : Math.max(0.05, nice)
}

/** The number a setting's field shows now: the person's edit if it parses, else the live value. */
function shownValue(s: ServerPane, x: Setting): number {
  const text = s.drafts[x.key]
  if (text === undefined) return x.value
  const n = Number(text.trim().replace(',', '.'))
  return Number.isFinite(n) ? n : x.value
}

async function nudge($: EngineInterface, key: string, dir: number): Promise<void> {
  const s = await read($, server)
  const x = s.settings.find(y => y.key === key)
  if (!x) return
  const step = stepOf(x)
  const next = Math.min(x.max, Math.max(x.min, Math.round((shownValue(s, x) + dir * step) / step) * step))
  await setDraft($, key, fmt(Number(next.toFixed(x.int ? 0 : 2))))
}

async function openManagerPane($: EngineInterface): Promise<{ text: string }> {
  await $.ui.open({ id: PANE, title: TITLE })
  await refresh($)

  return { text: 'Панель клиентов и деплоя открыта.' }
}

// ---------------------------------------------------------------- hooks

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    root = await findRoot($, e.cwd)
    await $.command.register({ name: 'manager', description: 'Открыть панель BluffCards: клиенты и деплой' })
    await $.command.register({ name: 'clients', description: 'То же, что /manager: панель клиентов и деплоя BluffCards' })
    await $.command.register({ name: 'bluff-server', description: 'Открыть панель сервера BluffCards: настройки, консоль Nakama, хост' })
    void $.ui.open({ id: PANE, title: TITLE })
    void refresh($)

    return next(e)
  })

  // /manager and its older name /clients bring the clients and deploy pane back after it was closed.
  on('command.run', { command: 'manager' }, async $ => openManagerPane($))
  on('command.run', { command: 'clients' }, async $ => openManagerPane($))

  on('command.run', { command: 'bluff-server' }, async $ => {
    await openServerPane($)

    return { text: 'Панель сервера открыта.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button, Link } = $.ui.resolve(e)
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
        {v.log.length > 0 && <Text bold>Журнал команд</Text>}
        {v.log.map((line, i) => (
          <Text key={`clog-${i}`} dimColor mono wrap="truncate-end">{line}</Text>
        ))}
        <Text bold>Тестовый хост</Text>
        <Text>
          Браузерная версия: <Link href={`https://${HOST_NAME}`}>{HOST_NAME}</Link>
        </Text>
        <Text dimColor>Web-сборка и модуль Nakama на {HOST_NAME}; Nakama перезапускается, если модуль изменился.</Text>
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
          <Text key={`log-${i}`} dimColor mono wrap="truncate-end">{line}</Text>
        ))}
        <Button key="server-pane" onPress={() => openServerPane($)}>Сервер: настройки, консоль, хост…</Button>
      </Box>
    )
  })

  on('ui.render', { component: 'Pane', requestId: SERVER_PANE }, async ($, e) => {
    const { Box, Text, Button, Input, Select, Link } = $.ui.resolve(e)
    const s = await read($, server)
    const p = pending(s)
    const tunnel = /^tunnel up (\d+) (\d+)$/.exec(s.tunnel)
    const consoleUrl = tunnel ? `http://127.0.0.1:${tunnel[2]}` : ''
    const where = s.target === 'host' ? `хост ${HOST_NAME}` : 'локальный сервер'
    const groups = s.settings.map(x => x.group).filter((g, i, all) => all.indexOf(g) === i)

    return (
      <Box flexDirection="column" gap={1}>
        <Text bold>Хост {HOST_NAME}</Text>
        <Box flexDirection="row" gap={1} flexWrap="wrap">
          <Button key="console" variant="primary" onPress={() => hostAction($, 'Консоль Nakama', ['-Console'])}>Консоль Nakama</Button>
          {tunnel && <Button key="tunnel-close" onPress={() => hostAction($, 'Закрыть туннель', ['-CloseTunnel'])}>Закрыть туннель</Button>}
          <Button key="shell" onPress={() => hostAction($, 'Терминал хоста', ['-Shell'])}>Терминал хоста</Button>
          <Button key="container" onPress={() => hostAction($, 'Контейнер Nakama', ['-Container'])}>Контейнер Nakama</Button>
        </Box>
        {tunnel ? (
          <Box flexDirection="column">
            <Box flexDirection="row" gap={1}>
              <Text dimColor>Туннель к консоли открыт (ssh pid {tunnel[1]}):</Text>
              <Link href={consoleUrl}>{consoleUrl}</Link>
            </Box>
            <Text dimColor>Логин и пароль — NAKAMA_CONSOLE_USERNAME / NAKAMA_CONSOLE_PASSWORD в /opt/bluffcards/server/.env на хосте.</Text>
          </Box>
        ) : (
          <Text dimColor>Консоль Nakama слушает только на самом хосте: кнопка поднимает ssh-туннель и открывает браузер.</Text>
        )}

        <Text bold>Настройки сервера</Text>
        <Box flexDirection="row" gap={1} alignItems="center">
          <Select
            key="target"
            label="Сервер"
            value={s.target}
            options={[{ value: 'local', label: 'Локальный (server/.env)' }, { value: 'host', label: `Хост ${HOST_NAME}` }]}
            onSelect={value => setTarget($, value)}
          />
          <Button key="load" onPress={() => load($)}>Загрузить</Button>
        </Box>
        <Text dimColor>Новые столы получают новые значения сразу, без деплоя; идущие доигрывают со старыми.</Text>
        {s.settings.length > 0 && <Text dimColor>{where}, загружено в {s.loadedAt}</Text>}
        {s.settings.length === 0 && s.busy && <Text dimColor>Загружаю настройки ({where})…</Text>}
        {s.settings.length === 0 && !s.busy && s.target === 'local' && (
          <Box flexDirection="row" gap={1} alignItems="center">
            <Text dimColor>Локальный сервер не загружен.</Text>
            <Button key="to-host" variant="primary" onPress={() => setTarget($, 'host')}>Открыть настройки хоста</Button>
          </Box>
        )}
        {groups.map(group => (
          <Box key={`g-${group}`} flexDirection="column" gap={1}>
            <Text bold>{group}</Text>
            <Box flexDirection="row" flexWrap="wrap" gap={1}>
              {s.settings.filter(x => x.group === group).map(x => {
                const draft = s.drafts[x.key]
                const shown = shownValue(s, x)
                const edited = draft !== undefined && draft.trim().replace(',', '.') !== fmt(x.value)
                const span = x.max - x.min
                const pct = span > 0 ? Math.round((Math.min(x.max, Math.max(x.min, shown)) - x.min) / span * 100) : 0
                const fill = edited ? 'suggestion' : x.override !== null ? 'warning' : 'success'
                return (
                  <Box
                    key={`card-${x.key}`}
                    flexDirection="column"
                    gap={1}
                    padding={1}
                    width="48%"
                    minWidth={30}
                    borderStyle="round"
                    borderColor={edited ? 'suggestion' : x.override !== null ? 'warning' : 'subtle'}
                  >
                    <Box flexDirection="row" justifyContent="space-between" alignItems="center">
                      <Text bold>{x.label}</Text>
                      {edited ? <Text color="cyan">правка</Text> : x.override !== null ? <Text color="yellow">изменено</Text> : null}
                    </Box>
                    <Box flexDirection="row" gap={1} alignItems="center">
                      <Button key={`dec-${x.key}`} label={`Уменьшить: ${x.label}`} onPress={() => nudge($, x.key, -1)}>−</Button>
                      <Text bold>{fmt(shown)}{x.unit !== '' ? ` ${x.unit}` : ''}</Text>
                      <Button key={`inc-${x.key}`} label={`Увеличить: ${x.label}`} onPress={() => nudge($, x.key, 1)}>+</Button>
                      <Text dimColor>шаг {fmt(stepOf(x))}</Text>
                    </Box>
                    <Box width="100%" height={1} backgroundColor="subtle">
                      <Box width={`${pct}%`} height={1} backgroundColor={fill} />
                    </Box>
                    <Input
                      key={`in-${x.key}`}
                      label="Точное значение"
                      value={draft ?? fmt(x.value)}
                      submitLabel="ок"
                      onInput={text => setDraft($, x.key, text)}
                      onSubmit={text => setDraft($, x.key, text)}
                    />
                    <Box flexDirection="row" gap={1} alignItems="center">
                      <Text dimColor>
                        {fmt(x.min)}–{fmt(x.max)} · по умолчанию {fmt(x.base)}
                      </Text>
                      {(x.override !== null || edited) && (
                        <Button key={`reset-${x.key}`} plain onPress={() => setDraft($, x.key, fmt(x.base))}>↺ по умолчанию</Button>
                      )}
                    </Box>
                  </Box>
                )
              })}
            </Box>
          </Box>
        ))}
        {s.settings.length > 0 && (s.confirm === 'apply' ? (
          <Box flexDirection="row" gap={1} alignItems="center">
            <Text>Применить {p.set.length} на хосте? Игроки получат это в новых столах.</Text>
            <Button key="apply-yes" variant="primary" onPress={() => apply($, true)}>Да, применить</Button>
            <Button key="apply-no" onPress={() => cancel($)}>Отмена</Button>
          </Box>
        ) : s.confirm === 'reset' ? (
          <Box flexDirection="row" gap={1} alignItems="center">
            <Text>Вернуть все настройки ({where}) к умолчаниям?</Text>
            <Button key="reset-yes" variant="primary" onPress={() => resetAll($, true)}>Да, сбросить</Button>
            <Button key="reset-no" onPress={() => cancel($)}>Отмена</Button>
          </Box>
        ) : (
          <Box flexDirection="row" gap={1} flexWrap="wrap">
            <Button key="apply" variant="primary" onPress={() => apply($, false)}>
              {p.set.length > 0 ? `Применить (${p.set.length})` : 'Применить'}
            </Button>
            <Button key="drop-edits" onPress={() => update($, server, (v): ServerPane => ({ ...v, drafts: {}, note: '', noteBad: false }))}>Отменить правки</Button>
            <Button key="reset-all" onPress={() => resetAll($, false)}>Сбросить всё к умолчаниям</Button>
          </Box>
        ))}
        {s.note !== '' && (s.noteBad ? <Text color="red">{s.note}</Text> : <Text dimColor>{s.note}</Text>)}
        {s.log.length > 0 && <Text bold>Журнал команд</Text>}
        {s.log.map((line, i) => (
          <Text key={`slog-${i}`} dimColor mono wrap="truncate-end">{line}</Text>
        ))}
      </Box>
    )
  })
}
