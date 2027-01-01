import { expect, mock, test } from 'claude-code/testing'

// Run: claude plugin test .claude/mods/manager
const PANE = {
  plugin: 'manager', component: 'Pane', requestId: 'bluff-clients', surface: 'desktop',
  props: { title: 'x', isFocused: false, bodyColumns: 60, placement: 'dock', scroll: { offset: 0, bodyRows: 60 }, view: {} },
} as const

function engine(on: any): void {
  mock.store(on)
  on('command.register', () => ({ value: { command: 'x' } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('ui.toast', () => ({ value: undefined }))
  on('session.start', (_: unknown, e: any) => ({ cwd: e.cwd }))
  on('fs.stat', () => ({ value: { kind: 'file' } }))
  on('process.run', () => ({ value: { exitCode: 0, stdout: '', stderr: '' } }))
}

test('a deploy button runs its script and shows its output', async ($, on) => {
  engine(on)
  const ran: string[] = []
  on('process.spawn', async function* (_: unknown, e: any) {
    ran.push(e.argv.join(' '))
    yield { stream: 'stdout', text: '== export web\n' }
    yield { stream: 'stdout', text: 'done\n' }
    return { value: { code: 0, signal: null } }
  })
  await $.session.start({ cwd: 'D:\\game', surface: 'desktop', isInteractive: true })
  const ui = await $.ui.mount(PANE)
  await ui.press({ key: 'deploy-release' })
  await ui.press({ key: 'deploy-yes-release' })
  expect(ran.length).toBe(1)
  expect(ran[0]?.includes('deploy_release.ps1')).toBe(true)
  expect((await ui.find({ type: 'Text', text: /Готово/ }))?.text).toBe('Готово')
  expect((await ui.find({ type: 'Text', text: /export web/ }))?.text).toBe('== export web')
  await ui.unmount()
})

test('a failed script says so', async ($, on) => {
  engine(on)
  on('process.spawn', async function* () {
    yield { stream: 'stdout', text: 'BC_DEV is on\n' }
    return { value: { code: 1, signal: null } }
  })
  await $.session.start({ cwd: 'D:\\game', surface: 'desktop', isInteractive: true })
  const ui = await $.ui.mount(PANE)
  await ui.press({ key: 'deploy-dry-dev' })
  expect((await ui.find({ type: 'Text', text: /Ошибка деплоя/ }))?.text).toBe('Ошибка деплоя')
  await ui.unmount()
})
