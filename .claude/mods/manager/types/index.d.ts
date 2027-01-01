/** A running game client: its profile name and process id. */
export type Client = { profile: string; pid: number }

/** A site of the host (tools/host_sites.ps1): 'dev' for tests, 'release' for players. */
export type Site = 'dev' | 'release'

/** Deploy to a site: 'idle', 'confirm' (asked once more), 'running', 'done', 'failed'. */
export type DeployStage = 'idle' | 'confirm' | 'running' | 'done' | 'failed'

/** What the clients pane shows: how many to start, who runs, the last script answer, the deploy,
 *  the commands of the last action and their output. */
export type Manager = {
  count: number
  clients: Client[]
  busy: boolean
  note: string
  deploy: DeployStage
  deploySite: Site
  deployLog: string[]
  log: string[]
}

/** Which Nakama the server pane talks to. */
export type Target = 'local' | Site

/** One live server setting as RPC bc_admin_tuning reports it (server/ts/src/tuning.ts). */
export type Setting = {
  key: string
  group: string
  label: string
  unit: string
  min: number
  max: number
  int: boolean
  default: number
  base: number
  override: number | null
  value: number
}

/** What the server pane shows: the target, its settings, the person's unsaved edits (text by key),
 *  a pending confirmation, the tunnel to the host console, the commands of the last action. */
export type ServerPane = {
  target: Target
  settings: Setting[]
  loadedFrom: Target | ''
  loadedAt: string
  drafts: Record<string, string>
  confirm: 'none' | 'apply' | 'reset'
  busy: boolean
  note: string
  noteBad: boolean
  tunnel: string
  log: string[]
}

declare module 'claude-code' {
  interface PluginState {
    manager: { view: Shaped<Manager>; server: Shaped<ServerPane> }
  }
}
