/** A running game client: its profile name and process id. */
export type Client = { profile: string; pid: number }

/** Deploy to the test host: 'idle', 'confirm' (asked once more), 'running', 'done', 'failed'. */
export type DeployStage = 'idle' | 'confirm' | 'running' | 'done' | 'failed'

/** What the pane shows: how many to start, who runs, the last script answer, the deploy. */
export type Manager = {
  count: number
  clients: Client[]
  busy: boolean
  note: string
  deploy: DeployStage
  deployLog: string[]
}

declare module 'claude-code' {
  interface PluginState {
    manager: { view: Shaped<Manager> }
  }
}
