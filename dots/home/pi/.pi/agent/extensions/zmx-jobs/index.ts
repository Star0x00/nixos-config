/**
 * zmx-jobs - non-blocking background jobs in zmx sessions.
 *
 * `zmx_job start` launches a command detached through the zmx skill helper and
 * returns at once. A watcher waits on the session outside the agent turn and
 * sends a `zmx-job` message with the exit code and log tail when it finishes,
 * so the main conversation can keep working without polling or a subagent.
 */

import { spawn, type ChildProcess } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";
import { StringEnum } from "@earendil-works/pi-ai";
import {
	type ExtensionAPI,
	getAgentDir,
	type MessageRenderer,
} from "@earendil-works/pi-coding-agent";
import { Text } from "@earendil-works/pi-tui";
import { Type } from "typebox";

const MESSAGE_TYPE = "zmx-job";
const JOB_LABEL = "pi_job";
const OWNER_LABEL = "pi_owner";

const DEFAULT_TAIL_LINES = 40;
const STATUS_TAIL_LINES = 20;
const MAX_TAIL_LINES = 200;
const MAX_LOG_CHARS = 6000;
const MAX_LOG_BYTES = 256 * 1024;
const HELPER_TIMEOUT_MS = 15000;
const ZMX_COMMAND_TIMEOUT_MS = 5000;

const SESSION_NAME = /^pi-[A-Za-z0-9][A-Za-z0-9._-]{0,60}$/;

type JobStatus = "running" | "done" | "killed";

interface Job {
	session: string;
	command: string;
	shell?: "bash" | "nu";
	cwd?: string;
	log: string;
	startedAt: number;
	endedAt?: number;
	status: JobStatus;
	exitCode?: number;
}

interface ZmxJobDetails {
	session?: string;
	exitCode?: number;
	log?: string;
	command?: string;
	cwd?: string;
	watcherError?: string;
	startedAt?: number;
	endedAt?: number;
}

interface RunResult {
	code: number;
	stdout: string;
	stderr: string;
}

const SKILL_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../skills/zmx");

function helperPath(): string {
	const candidates = [
		path.join(SKILL_DIR, "scripts/zmx-run.sh"),
		path.join(getAgentDir(), "skills/zmx/scripts/zmx-run.sh"),
	];
	return candidates.find((candidate) => fs.existsSync(candidate)) ?? candidates[0];
}

function logPath(session: string): string {
	return `/tmp/zmx-${session}.log`;
}

function runProcess(
	cmd: string,
	args: string[],
	options: { timeoutMs?: number; cwd?: string } = {},
): Promise<RunResult> {
	return new Promise((resolve) => {
		let stdout = "";
		let stderr = "";
		let settled = false;

		const child = spawn(cmd, args, {
			cwd: options.cwd,
			stdio: ["ignore", "pipe", "pipe"],
		});
		const timer = options.timeoutMs
			? setTimeout(() => {
					if (settled) return;
					settled = true;
					child.kill("SIGKILL");
					resolve({ code: 124, stdout, stderr: `${stderr}\ntimed out` });
				}, options.timeoutMs)
			: undefined;

		const finish = (code: number) => {
			if (settled) return;
			settled = true;
			if (timer) clearTimeout(timer);
			resolve({ code, stdout, stderr });
		};

		child.stdout?.on("data", (data) => {
			stdout += data.toString();
		});
		child.stderr?.on("data", (data) => {
			stderr += data.toString();
		});
		child.on("error", (error) => {
			stderr += String(error);
			finish(127);
		});
		child.on("close", (code, signal) => {
			finish(code ?? (signal ? 128 : 1));
		});
	});
}

function readLogTail(file: string, maxLines: number): string {
	try {
		const stat = fs.statSync(file);
		if (stat.size === 0) return "(log is empty)";
		const size = Math.min(stat.size, MAX_LOG_BYTES);
		const buffer = Buffer.alloc(size);
		const fd = fs.openSync(file, "r");
		try {
			fs.readSync(fd, buffer, 0, size, stat.size - size);
		} finally {
			fs.closeSync(fd);
		}
		const lines = buffer.toString("utf-8").split("\n");
		if (lines.length > 0 && lines[lines.length - 1] === "") lines.pop();
		const tail = lines.slice(-maxLines).join("\n");
		if (tail.length <= MAX_LOG_CHARS) return tail || "(log is empty)";
		return `...[truncated]\n${tail.slice(-MAX_LOG_CHARS)}`;
	} catch (error) {
		return `(could not read log: ${error instanceof Error ? error.message : String(error)})`;
	}
}

function isProcessAlive(pid: number): boolean {
	if (!Number.isInteger(pid) || pid <= 0) return false;
	try {
		process.kill(pid, 0);
		return true;
	} catch {
		return false;
	}
}

function clampTail(value: number | undefined, fallback: number): number {
	if (value === undefined || !Number.isFinite(value)) return fallback;
	return Math.max(1, Math.min(MAX_TAIL_LINES, Math.floor(value)));
}

const renderJobMessage: MessageRenderer<ZmxJobDetails> = (message, options, theme) => {
	const details = message.details;
	const session = details?.session ?? "job";
	const exitCode = details?.exitCode;
	const outcome =
		details?.watcherError !== undefined
			? theme.fg("warning", "ended")
			: exitCode === 0
				? theme.fg("success", "exit 0")
				: theme.fg("error", `exit ${exitCode ?? "?"}`);
	const header = `${theme.fg("toolTitle", theme.bold("zmx job"))} ${theme.fg("accent", session)} ${theme.fg("muted", outcome)}`;
	const body = typeof message.content === "string" ? message.content : "";
	const text = options.expanded ? `${header}\n${body}` : `${header}${theme.fg("dim", " · expand for log tail")}`;
	return new Text(text, options.outputPad, 0);
};

export default function (pi: ExtensionAPI): void {
	const jobs = new Map<string, Job>();
	const watchers = new Map<string, ChildProcess>();

	pi.registerMessageRenderer<ZmxJobDetails>(MESSAGE_TYPE, renderJobMessage);

	async function completeJob(job: Job, exitCode: number, watcherError?: string): Promise<void> {
		if (job.status !== "running") return;
		job.status = "done";
		if (watcherError) job.exitCode = undefined;
		else job.exitCode = exitCode;
		job.endedAt = Date.now();

		const tail = readLogTail(job.log, DEFAULT_TAIL_LINES);
		const lines = watcherError
			? [
					`Background job session=${job.session} ended unexpectedly (${watcherError})`,
					`log: ${job.log}`,
					`command: ${job.command}`,
				]
			: [
					`Background job finished: session=${job.session} exit=${exitCode}`,
					`log: ${job.log}`,
					`command: ${job.command}`,
				];
		if (job.cwd) lines.push(`cwd: ${job.cwd}`);
		lines.push("", `--- last ${DEFAULT_TAIL_LINES} lines of ${job.log} ---`, tail);
		lines.push("", `Inspect the log if needed, then report or continue. Clean up with zmx_job kill session=${job.session} when done.`);

		try {
			pi.sendMessage(
				{
					customType: MESSAGE_TYPE,
					content: lines.join("\n"),
					display: true,
					details: {
						session: job.session,
						exitCode: watcherError ? undefined : exitCode,
						log: job.log,
						command: job.command,
						cwd: job.cwd,
						watcherError,
						startedAt: job.startedAt,
						endedAt: job.endedAt,
					},
				},
				{ triggerTurn: true, deliverAs: "followUp" },
			);
		} catch {
			// The session may be shutting down; the job stays collectable via status.
		}

		void runProcess("zmx", ["set", job.session, `${JOB_LABEL}=`, `${OWNER_LABEL}=`], {
			timeoutMs: ZMX_COMMAND_TIMEOUT_MS,
		});
	}

	function startWatcher(job: Job): void {
		if (job.status !== "running") return;

		const previous = watchers.get(job.session);
		if (previous) {
			previous.removeAllListeners();
			previous.on("error", () => {});
			previous.kill();
		}

		const child = spawn("zmx", ["wait", job.session], { stdio: ["ignore", "ignore", "pipe"] });
		watchers.set(job.session, child);
		let stderr = "";
		child.stderr?.on("data", (data) => {
			stderr = `${stderr}${data.toString()}`.slice(-2000);
		});
		let settled = false;
		const finish = (code: number, error?: string) => {
			if (settled) return;
			settled = true;
			if (watchers.get(job.session) === child) watchers.delete(job.session);
			if (job.status !== "running") return;
			void completeJob(job, code, error);
		};
		child.on("error", (spawnError) => finish(127, `watcher failed: ${spawnError.message}`));
		child.on("close", (code, signal) => {
			const error = stderr.trim();
			finish(code ?? (signal ? 128 : 1), error || undefined);
		});
	}

	async function recoverJobs(): Promise<void> {
		const listed = await runProcess("zmx", ["ls", "--short"], { timeoutMs: ZMX_COMMAND_TIMEOUT_MS });
		if (listed.code !== 0) return;

		for (const name of listed.stdout.split(/\s+/).filter(Boolean)) {
			if (!SESSION_NAME.test(name) || jobs.has(name)) continue;

			const jobLabel = await runProcess("zmx", ["get", name, JOB_LABEL], {
				timeoutMs: ZMX_COMMAND_TIMEOUT_MS,
			});
			if (jobLabel.code !== 0) continue;

			const ownerLabel = await runProcess("zmx", ["get", name, OWNER_LABEL], {
				timeoutMs: ZMX_COMMAND_TIMEOUT_MS,
			});
			const owner = Number.parseInt(ownerLabel.stdout.trim(), 10);
			if (owner !== process.pid && isProcessAlive(owner)) continue;

			const job: Job = {
				session: name,
				command: "(recovered after restart; see log)",
				log: logPath(name),
				startedAt: Date.now(),
				status: "running",
			};
			jobs.set(name, job);
			startWatcher(job);
		}
	}

	function requireSession(session: string | undefined, action: string): string {
		if (!session?.trim()) throw new Error(`session is required for action=${action}`);
		const raw = session.trim();
		const name = raw.startsWith("pi-") ? raw : `pi-${raw}`;
		if (!SESSION_NAME.test(name)) {
			throw new Error("session name must match pi-[A-Za-z0-9][A-Za-z0-9._-]{0,60}");
		}
		return name;
	}

	pi.registerTool({
		name: "zmx_job",
		label: "zmx job",
		description:
			"Run and manage long-running commands in background zmx sessions. `start` launches a command detached and returns immediately; Pi automatically sends a zmx-job message with the exit code and log tail when it finishes, so the conversation keeps going while builds, tests, installs, or dev servers run. Pi-owned sessions always use the pi- prefix; short names are prefixed automatically (build -> pi-build). Actions: start (session, command, optional shell/cwd), status (session, tail), list, kill (session).",
		promptSnippet: "Run long commands in the background and get notified when they finish",
		promptGuidelines: [
			"Use zmx_job start instead of bash for commands expected to take more than ~30 seconds (builds, test suites, installs, deploys, dev servers), so the conversation does not block.",
			"After zmx_job start, continue other work or tell the user the job is running. Do not poll in a loop and do not spawn a subagent to wait on the job; a zmx-job message with exit code and log tail arrives automatically when it finishes.",
			"Use zmx_job status to check progress and zmx_job kill to clean up a finished session.",
		],
		parameters: Type.Object({
			action: StringEnum(["start", "status", "list", "kill"] as const),
			session: Type.Optional(
				Type.String({ description: "Session name, e.g. build or tests; the pi- prefix is added automatically (build -> pi-build). One per concurrent job." }),
			),
			command: Type.Optional(
				Type.String({
					description: "Command to run for action=start (bash syntax by default, or nushell with shell=nu).",
				}),
			),
			shell: Type.Optional(
				StringEnum(["bash", "nu"] as const, {
					description: "Shell for command: bash (default) or nu.",
				}),
			),
			cwd: Type.Optional(Type.String({ description: "Working directory for action=start (default: current directory)." })),
			tail: Type.Optional(Type.Number({ description: "Log lines returned by status (default 20)." })),
		}),

		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			if (params.action === "start") {
				const session = requireSession(params.session, "start");
				const command = params.command?.trim();
				if (!command) throw new Error("command is required for action=start");
				if (jobs.get(session)?.status === "running") {
					throw new Error(`session ${session} already has a running zmx_job; use another session or kill it first`);
				}

				const shell = params.shell ?? "bash";
				const cwd = params.cwd ? path.resolve(ctx.cwd, params.cwd) : ctx.cwd;
				if (!fs.existsSync(cwd) || !fs.statSync(cwd).isDirectory()) {
					throw new Error(`cwd is not a directory: ${cwd}`);
				}

				const log = logPath(session);
				const args = [session, "-d", "--log", log, "--cwd", cwd];
				if (shell === "nu") args.push("--nu", command);
				else args.push("--", "bash", "-c", command);

				const result = await runProcess(helperPath(), args, { timeoutMs: HELPER_TIMEOUT_MS });
				if (result.code !== 0) {
					const output = `${result.stdout}${result.stderr}`.trim();
					throw new Error(`could not start job in session ${session}: ${output || `exit ${result.code}`}`);
				}

				await runProcess(
					"zmx",
					["set", session, `${JOB_LABEL}=1`, `${OWNER_LABEL}=${process.pid}`],
					{ timeoutMs: ZMX_COMMAND_TIMEOUT_MS },
				);

				const job: Job = {
					session,
					command,
					shell,
					cwd,
					log,
					startedAt: Date.now(),
					status: "running",
				};
				jobs.set(session, job);
				startWatcher(job);

				return {
					content: [
						{
							type: "text",
							text: [
								`Started background job session=${session} log=${log}`,
								"Continue other work now; Pi will send a zmx-job message with the exit code and log tail when it finishes.",
								`Check progress: zmx_job status session=${session}`,
								`User can watch: zmx attach ${session}`,
							].join("\n"),
						},
					],
					details: { session, log, command, cwd, shell },
				};
			}

			if (params.action === "status") {
				const session = requireSession(params.session, "status");
				const job = jobs.get(session);
				const log = job?.log ?? logPath(session);
				const tailLines = clampTail(params.tail, STATUS_TAIL_LINES);
				const header = job
					? `session=${job.session} status=${job.status}${job.exitCode !== undefined ? ` exit=${job.exitCode}` : ""}\nlog=${job.log}\ncommand=${job.command}`
					: `no tracked zmx_job for session=${session}\nlog=${log}`;
				const tail = fs.existsSync(log)
					? `--- last ${tailLines} lines of ${log} ---\n${readLogTail(log, tailLines)}`
					: `no log at ${log}`;
				return {
					content: [{ type: "text", text: `${header}\n${tail}` }],
					details: { session, status: job?.status, exitCode: job?.exitCode, log },
				};
			}

			if (params.action === "list") {
				const lines = ["Tracked zmx_job jobs:"];
				if (jobs.size === 0) lines.push("  (none)");
				for (const job of jobs.values()) {
					const exit = job.exitCode !== undefined ? ` exit=${job.exitCode}` : "";
					lines.push(`  ${job.session} status=${job.status}${exit} log=${job.log}`);
				}
				const listed = await runProcess("zmx", ["ls"], { timeoutMs: ZMX_COMMAND_TIMEOUT_MS });
				lines.push("", "zmx sessions:", listed.stdout.trim() || "(none)");
				return {
					content: [{ type: "text", text: lines.join("\n") }],
					details: { jobs: Array.from(jobs.values()) },
				};
			}

			if (params.action === "kill") {
				const session = requireSession(params.session, "kill");
				const job = jobs.get(session);
				if (job?.status === "running") job.status = "killed";

				const watcher = watchers.get(session);
				if (watcher) {
					watcher.removeAllListeners();
					watcher.on("error", () => {});
					watcher.kill();
					watchers.delete(session);
				}

				const result = await runProcess("zmx", ["kill", session, "--force"], {
					timeoutMs: ZMX_COMMAND_TIMEOUT_MS,
				});
				if (result.code !== 0) {
					const output = `${result.stdout}${result.stderr}`.trim();
					throw new Error(`zmx kill failed: ${output || `exit ${result.code}`}`);
				}
				jobs.delete(session);
				return {
					content: [{ type: "text", text: `Killed zmx session=${session}` }],
					details: { session },
				};
			}

			throw new Error(`unknown action: ${String(params.action)}`);
		},
	});

	pi.on("session_start", async (_event, ctx) => {
		if (!ctx.hasUI) return;
		await recoverJobs();
	});

	pi.on("session_shutdown", async () => {
		for (const watcher of watchers.values()) {
			watcher.removeAllListeners();
			watcher.on("error", () => {});
			watcher.kill();
		}
		watchers.clear();
		jobs.clear();
	});
}
