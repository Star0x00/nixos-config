---
name: zmx
description: "Run and control persistent terminal sessions with zmx, and run long jobs (builds, test suites, installs, deploys) in the background without blocking. Use when the user asks to run something in the background, keep working while a job runs, watch a long-running command's log, keep a PTY alive across turns, or drive an interactive CLI/TUI. Prefer the zmx_job tool for long commands; use the bundled helper and zmx CLI for interactive sessions and inspection."
---

# zmx: background jobs and sessions that survive tool calls

`zmx` keeps named PTYs alive across tool calls. Each session is a real
terminal; the user can join with `zmx attach <name>` (Ctrl+\ detaches).

Your `bash` tool blocks until its command exits; a timeout kills it and loses
the output. Anything slow or interactive belongs in zmx.

## Session names and ownership

Every session Pi creates must start with `pi-` (`pi-build`, `pi-test`,
`pi-web`, `pi-repl`, ...). `zmx_job` adds the `pi-` prefix automatically when
you pass a short name, and `zmx-run.sh` rejects names without it. Sessions
without the `pi-` prefix belong to the user: never send input to, relabel, or
kill them unless the user explicitly asks. `zmx ls` also shows `owner=pi` on
sessions the helper created.

## When to use

- **Long command (> ~30 s, or could exceed your timeout):** builds, test
  suites, installs, deploys, long downloads, watch modes, dev servers. Start
  it with the `zmx_job` tool (or the helper in detach mode) instead of `bash`.
- **Interactive program:** REPLs, TUIs, prompts, or another agent process.
  Start it in a session and type into it with `zmx send`.
- **User wants to watch or take over:** keep it in a named session and tell
  them `zmx attach pi-<name>`.
- **Not needed for short commands.** A quick `ls`, `grep`, or one-shot command
  that finishes in a few seconds is simpler with `bash`.

## Background workflow (do not block)

The `zmx_job` tool is the preferred path; it wraps the helper below and
notifies you when the job finishes.

1. Start the job:
   ```
   zmx_job start session=pi-tests command="cargo test" cwd=app
   ```
2. The tool returns immediately. Do not call `wait` right away, and **do not
   spawn a subagent to watch the job**: Pi's subagent tool runs synchronously,
   so a subagent that waits on the job blocks this turn anyway.
3. Continue with independent work or tell the user the job is running.
4. When the job exits, Pi sends you a `zmx-job` message with the exit code and
   log tail, which triggers a new turn. Inspect the log, fix failures, or
   report the result. Clean up with `zmx_job kill session=pi-<name>` when done.

Check progress without blocking: `zmx_job status session=<name>` (returns the
job state plus the latest log lines). If the tool is unavailable, use the
helper: start with `-d`, read the log or `zmx ls`, and collect later with
`--wait` (optionally `--timeout S`).

## Run things with the bundled helper

Resolve the skill directory from this file's location (Pi gives you the
absolute path when it advertises the skill):

```sh
SDIR=<skill-dir>
$SDIR/scripts/zmx-run.sh pi-build -- cargo build --release   # sync; exit code + log tail
$SDIR/scripts/zmx-run.sh pi-build -d -- cargo test           # background; returns at once
$SDIR/scripts/zmx-run.sh --wait pi-build --timeout 60        # collect later (124 = still running)
$SDIR/scripts/zmx-run.sh pi-web -d --nu 'cd repo; bun dev'   # shell logic in nushell
```

What it gives you:

- **argv travels as an array.** No quoting, no shell interpretation of your
  arguments, no 127 surprises.
- **Output goes to a log file** (`/tmp/zmx-<session>.log`, override with
  `--log FILE`), not the session's noisy terminal screen. You get
  `exit=<code> log=<path>` plus the last 25 lines; read the file for more.
- **The real exit code** becomes its own exit code (124 means still running
  after `--timeout S`; collect it later with `--wait`).

Options: `-d/--detach`, `--wait`, `--nu CODE`, `--log FILE`, `--err-log FILE`,
`--cwd DIR`, `--tail N` (`0` prints none), `--timeout S`. `--help` lists them.

`--wait` is idempotent: a finished task keeps its exit code, so re-running
`--wait` is safe. A dev server never exits, so never `--wait` on it; check its
log for readiness instead (`grep -q listening /tmp/zmx-pi-web.log`). Use one
session name per concurrent job: `run` commands in a session run in sequence.

## Why not plain `zmx run`

Worth knowing if you ever call zmx directly:

- `zmx run pi-build 'cd app && cargo build'` is wrong. Arguments are passed to
  the session shell as-is, so a quoted string becomes one command name and you
  get exit code 127. Also do not put `--` after the session name.
- Args containing a single quote **hang** `zmx run` (it does not escape them;
  the shell waits for the closing quote and zmx waits for its completion
  marker). The helper avoids this by executing a generated script file.
- A session's shell is the login shell from the user database (`/bin/bash`
  here); setting `SHELL` when creating a session does not change it. Use
  `nu -c '...'` (or the helper's `--nu`) for shell logic.

## Nushell for command logic

`nu -c` takes the whole script as one argument and its exit code propagates
(`exit 5` → 5; a failing external command reports its own status). Nu is
0.117 here:

- `;` sequences steps, `|` pipes, `print (expr)` prints, `save -f file` writes
  structured data, `^cmd` forces an external binary.
- `sleep` wants a duration: `sleep 3sec`, not `sleep 3`.
- `str uppercase`, not the deprecated `str upcase`.
- `o> file`, `e> file`, `o+e> file` redirect — with the helper you do not need
  to: it already redirects to the log.
- `nu --no-config-file -c '...'` skips config loading if it is slow or noisy.

## Reading and steering a session

```sh
zmx history pi-web --screen            # visible screen only
zmx history pi-web --scrollback 200    # screen + 200 rows above it
zmx history pi-web --vt | tail -50     # plain text scrollback
zmx tail pi-web                        # follow live output (blocks; wrap in `timeout 5`)
```

For programs that read input (prompts, TUIs, another agent process, an
interactive nu), start them with the helper in background mode and type into
them with `zmx send`. `send` writes raw bytes and appends no newline, so add
`\r`:

```sh
$SDIR/scripts/zmx-run.sh pi-repl -d --nu 'print prompt; let x = (input); print $"got ($x)"'
printf 'bob\r' | zmx send pi-repl
zmx send pi-repl "$(printf '\x03')"      # Ctrl-C
$SDIR/scripts/zmx-run.sh pi-agent -d --nu 'cd repo; claude'
printf 'continue\r' | zmx send pi-agent
```

`zmx print <name> <text>` draws text into the display for the human watching;
the program never sees it. `zmx write <name> <file>` writes stdin to a file
through the session (useful over SSH).

## Sessions and housekeeping

```sh
zmx ls                      # name, pid, clients, created, cwd, ended, exit_code, labels
zmx ls --short              # names only
zmx ls --short | grep -v '^pi-'   # sessions opened by the user
zmx ls | grep owner=pi      # sessions opened by Pi
zmx kill pi-build           # kill a Pi session (--force if it resists)
```

- After a run finishes, the session is still alive and reusable (same cwd, same
  shell state). Reuse the name; check `zmx ls --short` before creating one.
- Label sessions so both of you can find them: `zmx set pi-build project=api
  role=worker`, `zmx get pi-build [key]`, `zmx set pi-build project=` to unset,
  `zmx clear pi-build`, `zmx ls | grep project=api`.
- `zmx ls` is shared with the user. Rows without a `pi-` prefix are the user's
  sessions; do not send input to them or kill them. A session with `clients>0`
  has a human attached: do not send input to it or kill it. Only clean up
  sessions you created, and read the log before killing (it vanishes with the
  session).
- `zmx print-env <name> [key]` shows tracked environment variables (`-s` for
  shell `export` lines). `ZMX_SESSION` is injected inside a session;
  `ZMX_SESSION_PREFIX` namespaces the sessions you create.
- `attach` is for the user: from your bash tool it just blocks.

## Clean up when done

```sh
zmx_job kill session=pi-build   # or: zmx kill pi-build
```
