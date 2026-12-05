import type { Register } from 'claude-code'

const CLIENT_TIMEOUT_MS = 5000
const AGENTS_RE = /claude agents --cwd (\S.*?)\s*$/

const related = (a: string, b: string) => {
  const x = a.replace(/\/+$/, '')
  const y = b.replace(/\/+$/, '')
  return x === y || x.startsWith(`${y}/`) || y.startsWith(`${x}/`)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'img',
      description: 'Show a PNG image in a zellij floating pane',
      argumentHint: '<path>',
    })

    return next(e)
  })

  on('command.run', { command: 'img' }, async ($, e) => {
    const arg = e.args.trim()
    if (arg === '') return { text: 'Usage: /img <path-to-png>' }

    const cwd = await $.session.cwd()
    const home = arg === '~' || arg.startsWith('~/') ? await $.env.get('HOME') : undefined
    const expanded = home ? `${home.replace(/\/+$/, '')}${arg.slice(1)}` : arg
    const path = expanded.startsWith('/') ? expanded : `${cwd.replace(/\/+$/, '')}/${expanded}`

    let listed
    try {
      listed = await $.process.run(['zellij', 'list-sessions', '-n'], { timeoutMs: CLIENT_TIMEOUT_MS })
    } catch (err) {
      const reason = err instanceof Error ? err.message : String(err)
      return { text: `zellij list-sessions failed; nothing opened: ${reason}` }
    }
    if (listed.exitCode !== 0) {
      return { text: `zellij list-sessions failed; nothing opened: ${listed.stderr.trim()}` }
    }
    const sessions = listed.stdout
      .split('\n')
      .filter(line => line.trim() !== '' && !line.includes('EXITED'))
      .map(line => line.trim().split(/\s+/)[0] ?? '')
      .filter(name => name !== '')

    const withClients: string[] = []
    const candidates: string[] = []
    for (const s of sessions) {
      let stdout = ''
      try {
        const r = await $.process.run(
          ['zellij', 'action', 'list-clients'],
          { env: { ZELLIJ: '', ZELLIJ_SESSION_NAME: s }, timeoutMs: CLIENT_TIMEOUT_MS },
        )
        if (r.exitCode === 0) stdout = r.stdout
      } catch {
        continue
      }
      const clients = stdout.split('\n').slice(1).filter(l => l.trim() !== '')
      if (clients.length === 0) continue
      withClients.push(s)
      let panes: unknown
      try {
        const r = await $.process.run(
          ['zellij', 'action', 'list-panes', '-c', '-j'],
          { env: { ZELLIJ: '', ZELLIJ_SESSION_NAME: s }, timeoutMs: CLIENT_TIMEOUT_MS },
        )
        if (r.exitCode !== 0 || r.stdout.trim() === '') continue
        panes = JSON.parse(r.stdout)
      } catch {
        continue
      }
      if (!Array.isArray(panes)) continue
      const hit = panes.some((p: unknown) => {
        if (typeof p !== 'object' || p === null) return false
        const pane = p as { is_plugin?: unknown; exited?: unknown; pane_command?: unknown }
        if (pane.is_plugin !== false || pane.exited !== false) return false
        if (typeof pane.pane_command !== 'string') return false
        const m = AGENTS_RE.exec(pane.pane_command)
        return m !== null && related(m[1] ?? '', cwd)
      })
      if (hit) candidates.push(s)
    }

    let session: string
    if (candidates.length === 1) {
      session = candidates[0] as string
    } else if (candidates.length >= 2) {
      return { text: `Multiple zellij sessions match ${cwd}; nothing opened:\n${candidates.join('\n')}` }
    } else {
      const envSession = await $.env.get('ZELLIJ_SESSION_NAME')
      if (envSession !== undefined && withClients.includes(envSession)) {
        session = envSession
      } else {
        return {
          text: `No zellij session matches ${cwd}; nothing opened. Sessions with clients:\n${withClients.join('\n') || '(none)'}`,
        }
      }
    }

    const name = `img: ${path.split('/').pop() ?? path}`
    const opened = await $.process.run([
      'env', '-u', 'ZELLIJ', `ZELLIJ_SESSION_NAME=${session}`,
      'zellij', 'run', '--floating', '--close-on-exit', '--name', name,
      '--width', '80%', '--height', '70%', '--',
      'python3', '-I', `${$.plugin.root}/bin/view.py`, path,
    ])
    if (opened.exitCode !== 0) {
      return { text: `zellij run failed (session ${session}): ${opened.stderr.trim()}` }
    }
    return { text: `Opened ${path} in session ${session}: ${opened.stdout.trim()}` }
  })
}
