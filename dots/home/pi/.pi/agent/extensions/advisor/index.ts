import type { AgentToolResult } from "@earendil-works/pi-agent-core";
import type { ExtensionAPI, ExtensionCommandContext, ExtensionContext } from "@earendil-works/pi-coding-agent";
import type { AutocompleteItem } from "@earendil-works/pi-tui";
import { Type } from "typebox";
import { consultAdvisor, formatModelKey, resolveAdvisorModel, shortModelName, type AdvisorResult } from "./advisor.ts";
import { type AdvisorConfig, type AdvisorMode, type AdvisorSessionState, loadConfig, saveConfig } from "./config.ts";
import {
	renderAdvisorCall,
	renderAdvisorResult,
	renderReviewEntry,
	renderReviewMessage,
	type AdvisorEntryData,
	type AdvisorReviewDetails,
	type AdvisorToolDetails,
	waitingText,
} from "./render.ts";

const SESSION_STATE_TYPE = "advisor-state";
const REVIEW_MESSAGE_TYPE = "advisor-review";
const REVIEW_ENTRY_TYPE = "advisor-entry";
const THINKING_LEVELS = new Set(["minimal", "low", "medium", "high", "xhigh", "max"]);

function modeLabel(mode: AdvisorMode): string {
	if (mode === "tool") return "按需调用（tool）";
	if (mode === "steps") return "按步数定期审阅（steps）";
	return "按时间定期审阅（time）";
}

function advisorCompletions(prefix: string): AutocompleteItem[] | null {
	const parts = prefix.trimStart().split(/\s+/);
	if (parts.length <= 1) {
		const token = (parts[0] ?? "").toLowerCase();
		const subs: AutocompleteItem[] = [
			{ value: "on", label: "on", description: "打开顾问全局开关" },
			{ value: "off", label: "off", description: "关闭顾问全局开关" },
			{ value: "model", label: "model", description: "选择顾问模型" },
			{ value: "mode", label: "mode", description: "切换介入方式" },
			{ value: "every", label: "every", description: "设置按步数审阅的间隔" },
			{ value: "interval", label: "interval", description: "设置按时间审阅的间隔（秒）" },
			{ value: "timeout", label: "timeout", description: "设置单次咨询超时（秒）" },
			{ value: "status", label: "status", description: "显示当前顾问配置" },
		];
		const items = subs.filter((item) => item.value.startsWith(token));
		return items.length > 0 ? items : null;
	}
	if (parts[0].toLowerCase() === "mode") {
		const rest = parts.slice(1).join(" ").toLowerCase();
		const items: AutocompleteItem[] = [
			{ value: "tool", label: "tool", description: "主模型按需调用" },
			{ value: "steps", label: "steps", description: "每 N 步自动审阅" },
			{ value: "time", label: "time", description: "间隔一定时间后台审阅" },
		].filter((item) => item.value.startsWith(rest));
		return items.length > 0 ? items : null;
	}
	return null;
}

export default function advisorExtension(pi: ExtensionAPI): void {
	let globalConfig: AdvisorConfig = loadConfig();
	let sessionState: AdvisorSessionState = {};
	let noAdvisor = false;
	let runEnabledByFlag = false;
	let currentCtx: ExtensionContext | undefined;

	const activeWaits = new Map<string, { startedAt: number; timeoutMs: number }>();
	const activeConsultCancels = new Set<AbortController>();
	let waitCounter = 0;
	let statusTicker: ReturnType<typeof setInterval> | undefined;

	let turnSteps = 0;
	let reviewsThisTurn = 0;
	let timedReviewsThisTurn = 0;
	let preDeliveryReviewed = false;
	let turnActive = false;
	let turnGeneration = 0;
	let turnController: AbortController | undefined;
	let timedTimer: ReturnType<typeof setInterval> | undefined;
	let timedReviewInFlight = false;

	function effectiveConfig(): AdvisorConfig {
		return {
			...globalConfig,
			model: sessionState.model ?? globalConfig.model,
			reasoning: sessionState.reasoning ?? globalConfig.reasoning,
		};
	}

	function isAdvisorEnabled(): boolean {
		if (noAdvisor) return false;
		return (globalConfig.enabled || runEnabledByFlag) && sessionState.enabled !== false;
	}

	function modelLabel(): string {
		return shortModelName(effectiveConfig().model);
	}

	function reconstructSessionState(ctx: ExtensionContext): void {
		let next: AdvisorSessionState = {};
		for (const entry of ctx.sessionManager.getBranch()) {
			const raw = entry as { type?: string; customType?: string; data?: unknown };
			if (raw.type !== "custom" || raw.customType !== SESSION_STATE_TYPE) continue;
			if (!raw.data || typeof raw.data !== "object" || Array.isArray(raw.data)) continue;
			const data = raw.data as AdvisorSessionState;
			next = {};
			if (typeof data.enabled === "boolean") next.enabled = data.enabled;
			if (typeof data.model === "string" && data.model.trim()) next.model = data.model.trim();
			if (typeof data.reasoning === "string" && THINKING_LEVELS.has(data.reasoning)) {
				next.reasoning = data.reasoning as AdvisorSessionState["reasoning"];
			}
		}
		sessionState = next;
	}

	function persistSessionState(): void {
		pi.appendEntry<AdvisorSessionState>(SESSION_STATE_TYPE, { ...sessionState });
	}

	function updateAdvisorStatus(ctx: ExtensionContext | undefined): void {
		if (!ctx) return;
		currentCtx = ctx;
		if (!ctx.hasUI) return;
		if (!isAdvisorEnabled()) {
			ctx.ui.setStatus("advisor", undefined);
			return;
		}
		const base = `adv ${modelLabel()}`;
		const wait = activeWaits.values().next().value as { startedAt: number; timeoutMs: number } | undefined;
		if (!wait) {
			ctx.ui.setStatus("advisor", ctx.ui.theme.fg("accent", base));
			return;
		}
		const elapsed = Date.now() - wait.startedAt;
		let text = base;
		if (elapsed >= 35000) {
			text += ` · ${Math.round(elapsed / 1000)}s/${Math.max(1, Math.round(wait.timeoutMs / 1000))}s · 发消息可打断`;
		} else if (elapsed >= 15000) {
			text += ` · ${Math.round(elapsed / 1000)}s`;
		} else {
			text += " · 咨询中";
		}
		ctx.ui.setStatus("advisor", ctx.ui.theme.fg("accent", text));
	}

	function ensureStatusTicker(): void {
		if (statusTicker) return;
		statusTicker = setInterval(() => {
			if (currentCtx && activeWaits.size > 0) updateAdvisorStatus(currentCtx);
		}, 1000);
		(statusTicker as unknown as { unref?: () => void }).unref?.();
	}

	function beginWait(ctx: ExtensionContext, timeoutMs: number): string {
		const token = `wait-${++waitCounter}`;
		activeWaits.set(token, { startedAt: Date.now(), timeoutMs });
		currentCtx = ctx;
		ensureStatusTicker();
		updateAdvisorStatus(ctx);
		return token;
	}

	function endWait(token: string): void {
		activeWaits.delete(token);
		if (activeWaits.size === 0 && statusTicker) {
			clearInterval(statusTicker);
			statusTicker = undefined;
		}
		updateAdvisorStatus(currentCtx);
	}

	function updateActiveTools(ctx: ExtensionContext): void {
		currentCtx = ctx;
		const want = isAdvisorEnabled() && effectiveConfig().mode === "tool";
		const active = pi.getActiveTools();
		const has = active.includes("advisor");
		if (want && !has) pi.setActiveTools([...active, "advisor"]);
		else if (!want && has) pi.setActiveTools(active.filter((name) => name !== "advisor"));
	}

	function resetTurnCounters(): void {
		turnSteps = 0;
		reviewsThisTurn = 0;
		timedReviewsThisTurn = 0;
		preDeliveryReviewed = false;
	}

	function stopTimedTurn(): void {
		turnActive = false;
		if (timedTimer) {
			clearInterval(timedTimer);
			timedTimer = undefined;
		}
		if (turnController) {
			turnController.abort(new Error("advisor turn ended"));
			turnController = undefined;
		}
		timedReviewInFlight = false;
	}

	function startTimedTurn(ctx: ExtensionContext): void {
		stopTimedTurn();
		const generation = ++turnGeneration;
		turnActive = true;
		turnController = new AbortController();
		timedReviewInFlight = false;
		const cfg = effectiveConfig();
		if (!isAdvisorEnabled() || cfg.mode !== "time") return;
		timedTimer = setInterval(() => {
			void runTimedReview(ctx, generation);
		}, Math.max(1000, cfg.reviewIntervalMs));
		(timedTimer as unknown as { unref?: () => void }).unref?.();
	}

	function reviewDetails(result: AdvisorResult, stage: string): AdvisorReviewDetails {
		return {
			status: result.status,
			modelName: result.modelName,
			elapsedMs: result.elapsedMs,
			stage,
			verdict: result.verdict,
			errorMessage: result.errorMessage,
		};
	}

	function recordUsage(result: AdvisorResult, note: string): void {
		if (!result.usage || !result.model) return;
		try {
			pi.appendUsage({
				kind: "advisor",
				provider: result.model.provider,
				model: result.model.id,
				usage: result.usage,
				note,
			});
		} catch {
			// Usage accounting is best-effort.
		}
	}

	async function consultInterruptible(options: Parameters<typeof consultAdvisor>[0]): Promise<AdvisorResult> {
		const controller = new AbortController();
		activeConsultCancels.add(controller);
		try {
			return await consultAdvisor({ ...options, signals: [...(options.signals ?? []), controller.signal] });
		} finally {
			activeConsultCancels.delete(controller);
		}
	}

	async function runTimedReview(ctx: ExtensionContext, generation: number): Promise<void> {
		if (!turnActive || generation !== turnGeneration) return;
		const cfg = effectiveConfig();
		if (!isAdvisorEnabled() || cfg.mode !== "time") return;
		if (timedReviewInFlight) return;
		if (timedReviewsThisTurn >= Math.max(1, cfg.maxReviewsPerTurn)) return;
		timedReviewInFlight = true;
		timedReviewsThisTurn++;
		const controller = turnController;
		const token = beginWait(ctx, cfg.timeoutMs);
		try {
			const result = await consultInterruptible({
				ctx,
				config: cfg,
				stage: "mid-work",
				signals: [controller?.signal],
				timeoutMs: cfg.timeoutMs,
			});
			recordUsage(result, "advisor timed review");
			if (generation !== turnGeneration || !turnActive) return;
			const details = reviewDetails(result, "mid-work");
			if (result.status === "ok") {
				pi.sendMessage<AdvisorReviewDetails>(
					{
						customType: REVIEW_MESSAGE_TYPE,
						content: result.text,
						display: true,
						details,
					},
					{ deliverAs: "steer" },
				);
			} else if (result.status !== "aborted") {
				const data: AdvisorEntryData = { ...details, text: result.text };
				pi.appendEntry<AdvisorEntryData>(REVIEW_ENTRY_TYPE, data);
			}
		} finally {
			endWait(token);
			if (generation === turnGeneration) timedReviewInFlight = false;
		}
	}

	function notifyEnabled(
		ctx: ExtensionContext,
		model: { provider: string; id: string } | undefined,
		key: string,
	): void {
		const modelName = model?.id ?? shortModelName(key);
		const provider = model?.provider ?? key.slice(0, Math.max(0, key.indexOf("/")));
		ctx.ui.notify(
			`顾问已开启：完整对话（含工具结果和图片）会发送给 ${provider || "所选提供方"} 的 ${modelName}。`,
			"info",
		);
	}

	async function openModelPicker(ctx: ExtensionCommandContext, filter: string): Promise<void> {
		if (noAdvisor) {
			ctx.ui.notify("顾问已被 --no-advisor 禁用。", "warning");
			return;
		}
		currentCtx = ctx;
		const available = ctx.modelRegistry.getAvailable();
		const query = filter.trim().toLowerCase();
		const models = available
			.map((model) => ({ model, key: formatModelKey(model) }))
			.filter(
				({ model, key }) =>
					!query ||
					key.toLowerCase().includes(query) ||
					model.id.toLowerCase().includes(query) ||
					model.name.toLowerCase().includes(query),
			)
			.sort((a, b) => a.key.localeCompare(b.key));
		if (models.length === 0) {
			ctx.ui.notify("没有可用的顾问模型。", "error");
			return;
		}
		if (!ctx.hasUI) {
			ctx.ui.notify("当前模式无法打开模型选择器。", "warning");
			return;
		}
		const offLabel = "Off";
		const choice = await ctx.ui.select("选择顾问模型", [offLabel, ...models.map((m) => m.key)]);
		if (!choice) return;
		if (choice === offLabel) {
			sessionState = { ...sessionState, enabled: false };
			persistSessionState();
			globalConfig = { ...globalConfig, enabled: false };
			saveConfig(globalConfig);
			runEnabledByFlag = false;
			updateActiveTools(ctx);
			updateAdvisorStatus(ctx);
			ctx.ui.notify("顾问已关闭。", "info");
			return;
		}
		const resolved = resolveAdvisorModel(ctx, choice);
		if (!resolved.model) {
			ctx.ui.notify(resolved.error ?? "无法选择该模型", "error");
			return;
		}
		const wasEnabled = isAdvisorEnabled();
		const previousModel = effectiveConfig().model;
		sessionState = { ...sessionState, enabled: true, model: choice };
		persistSessionState();
		globalConfig = { ...globalConfig, enabled: true, model: choice };
		saveConfig(globalConfig);
		updateActiveTools(ctx);
		updateAdvisorStatus(ctx);
		if (!wasEnabled) notifyEnabled(ctx, resolved.model, choice);
		else if (previousModel !== choice) ctx.ui.notify(`顾问模型已切换为 ${choice}。`, "info");
	}

	pi.registerMessageRenderer<AdvisorReviewDetails>(REVIEW_MESSAGE_TYPE, renderReviewMessage);
	pi.registerEntryRenderer<AdvisorEntryData>(REVIEW_ENTRY_TYPE, renderReviewEntry);

	pi.registerFlag("advisor", {
		description: "Enable the advisor for this session",
		type: "boolean",
		default: false,
	});
	pi.registerFlag("no-advisor", {
		description: "Disable the advisor completely",
		type: "boolean",
		default: false,
	});

	pi.registerTool({
		name: "advisor",
		label: "Advisor",
		description: "Hand the full conversation to the advisor model and get its review and advice.",
		promptSnippet: "Consult the advisor model for a review before major changes, when stuck, or before finishing",
		promptGuidelines: [
			"Use advisor after reading code and gathering facts, before writing anything, to confirm your reading and plan.",
			"Use advisor when the same error keeps coming back or the approach is not converging.",
			"Use advisor before abandoning the current plan.",
			"Use advisor when you believe the task is done: save the deliverable first, then ask for a review.",
			"Take advisor's advice seriously but not blindly. If a step fails or reliable evidence contradicts a point, state the conflict and consult again.",
			"The advisor only sees the conversation. If the user wants the advisor to check something specific, it must be stated in the conversation.",
		],
		parameters: Type.Object({
			focus: Type.Optional(Type.String({ description: "Optional focus for the advisor's review" })),
		}),
		defaultActive: false,
		async execute(_toolCallId, params, signal, onUpdate, ctx) {
			currentCtx = ctx;
			const cfg = effectiveConfig();
			if (!isAdvisorEnabled() || cfg.mode !== "tool") {
				return {
					content: [{ type: "text", text: "顾问当前未开启，或不在按需调用模式。" }],
					details: {
						status: "unavailable",
						modelName: modelLabel(),
						elapsedMs: 0,
						timeoutMs: cfg.timeoutMs,
						focus: params.focus,
						stage: "tool",
						errorMessage: "advisor inactive",
					} satisfies AdvisorToolDetails,
				};
			}

			const startedAt = Date.now();
			const token = beginWait(ctx, cfg.timeoutMs);
			const pendingDetails = (): AdvisorToolDetails => ({
				status: "pending",
				modelName: modelLabel(),
				elapsedMs: Date.now() - startedAt,
				timeoutMs: cfg.timeoutMs,
				focus: params.focus,
				stage: "tool",
			});
			onUpdate?.({ content: [{ type: "text", text: waitingText(0, cfg.timeoutMs) }], details: pendingDetails() });
			const ticker = setInterval(() => {
				const elapsed = Date.now() - startedAt;
				onUpdate?.({ content: [{ type: "text", text: waitingText(elapsed, cfg.timeoutMs) }], details: pendingDetails() });
			}, 1000);

			try {
				const result = await consultInterruptible({
					ctx,
					config: cfg,
					stage: "tool",
					focus: params.focus,
					signals: [signal, ctx.signal],
					timeoutMs: cfg.timeoutMs,
				});
				const details: AdvisorToolDetails = {
					status: result.status,
					modelName: result.modelName,
					elapsedMs: result.elapsedMs,
					timeoutMs: cfg.timeoutMs,
					focus: params.focus,
					stage: "tool",
					errorMessage: result.errorMessage,
					verdict: result.verdict,
				};
				const toolResult: AgentToolResult<AdvisorToolDetails> = {
					content: [{ type: "text", text: result.text }],
					details,
				};
				if (result.usage) toolResult.usage = result.usage;
				return toolResult;
			} finally {
				clearInterval(ticker);
				endWait(token);
			}
		},
		renderCall(args, theme, context) {
			return renderAdvisorCall(args, theme, context, modelLabel());
		},
		renderResult(result, options, theme, context) {
			return renderAdvisorResult(result, options, theme, context);
		},
	});

	pi.registerCommand("advisor", {
		description: "Configure the advisor model and review mode",
		getArgumentCompletions: (prefix) => advisorCompletions(prefix),
		handler: async (args, ctx) => {
			currentCtx = ctx;
			if (noAdvisor && args.trim() && !/^(off|status)\b/i.test(args.trim())) {
				ctx.ui.notify("顾问已被 --no-advisor 禁用。", "warning");
				return;
			}
			const tokens = args.trim().split(/\s+/).filter(Boolean);
			const sub = (tokens[0] ?? "").toLowerCase();

			if (!sub) {
				await openModelPicker(ctx, "");
				return;
			}
			if (sub === "model") {
				await openModelPicker(ctx, tokens.slice(1).join(" "));
				return;
			}
			if (sub === "on") {
				if (noAdvisor) {
					ctx.ui.notify("顾问已被 --no-advisor 禁用。", "warning");
					return;
				}
				const wasEnabled = isAdvisorEnabled();
				sessionState = { ...sessionState, enabled: true };
				persistSessionState();
				globalConfig = { ...globalConfig, enabled: true };
				saveConfig(globalConfig);
				runEnabledByFlag = true;
				const cfg = effectiveConfig();
				const resolved = resolveAdvisorModel(ctx, cfg.model);
				updateActiveTools(ctx);
				updateAdvisorStatus(ctx);
				if (!resolved.model) {
					ctx.ui.notify(`顾问已开启，但${resolved.error}。用 /advisor model 选择模型。`, "warning");
				} else if (!wasEnabled) {
					notifyEnabled(ctx, resolved.model, cfg.model);
				} else {
					ctx.ui.notify("顾问已开启。", "info");
				}
				return;
			}
			if (sub === "off") {
				globalConfig = { ...globalConfig, enabled: false };
				saveConfig(globalConfig);
				runEnabledByFlag = false;
				updateActiveTools(ctx);
				updateAdvisorStatus(ctx);
				ctx.ui.notify("顾问已关闭。", "info");
				return;
			}
			if (sub === "mode") {
				let modeArg = tokens[1]?.toLowerCase();
				if (!modeArg && ctx.hasUI) {
					const choice = await ctx.ui.select("选择顾问介入方式", [
						"tool — 主模型按需调用",
						"steps — 每 N 步自动审阅",
						"time — 每隔一段时间后台审阅",
					]);
					if (!choice) return;
					modeArg = choice.split(" ")[0];
				}
				if (modeArg !== "tool" && modeArg !== "steps" && modeArg !== "time") {
					ctx.ui.notify("用法：/advisor mode tool|steps|time", "warning");
					return;
				}
				globalConfig = { ...globalConfig, mode: modeArg };
				saveConfig(globalConfig);
				updateActiveTools(ctx);
				updateAdvisorStatus(ctx);
				ctx.ui.notify(`顾问介入方式已设为：${modeLabel(modeArg)}`, "info");
				return;
			}
			if (sub === "every") {
				const value = Number(tokens[1]);
				if (!Number.isInteger(value) || value < 1) {
					ctx.ui.notify("用法：/advisor every <正整数>", "warning");
					return;
				}
				globalConfig = { ...globalConfig, reviewEverySteps: value };
				saveConfig(globalConfig);
				ctx.ui.notify(`步数间隔已设为 ${value} 步。`, "info");
				return;
			}
			if (sub === "interval") {
				const value = Number(tokens[1]);
				if (!Number.isFinite(value) || value <= 0) {
					ctx.ui.notify("用法：/advisor interval <秒数>", "warning");
					return;
				}
				const ms = Math.round(value * 1000);
				globalConfig = { ...globalConfig, reviewIntervalMs: ms };
				saveConfig(globalConfig);
				ctx.ui.notify(`时间间隔已设为 ${Math.round(ms / 1000)} 秒。`, "info");
				return;
			}
			if (sub === "timeout") {
				const value = Number(tokens[1]);
				if (!Number.isFinite(value) || value <= 0) {
					ctx.ui.notify("用法：/advisor timeout <秒数>", "warning");
					return;
				}
				const ms = Math.round(value * 1000);
				globalConfig = { ...globalConfig, timeoutMs: ms };
				saveConfig(globalConfig);
				ctx.ui.notify(`单次咨询超时已设为 ${Math.round(ms / 1000)} 秒。`, "info");
				return;
			}
			if (sub === "status") {
				const cfg = effectiveConfig();
				const resolved = resolveAdvisorModel(ctx, cfg.model);
				const globalOn = globalConfig.enabled || runEnabledByFlag;
				const sessionText =
					sessionState.enabled === false
						? "本会话关闭"
						: sessionState.enabled === true
							? "本会话开启"
							: "本会话继承总开关";
				const lines = [
					`顾问：${isAdvisorEnabled() ? "开启" : "关闭"}（总开关：${globalOn ? "开" : "关"}，${sessionText}）`,
					`模式：${modeLabel(cfg.mode)}`,
					`顾问模型：${cfg.model}（${cfg.reasoning}）${resolved.model ? "" : " — 不可用"}`,
					`步数间隔：${cfg.reviewEverySteps} 步`,
					`时间间隔：${Math.round(cfg.reviewIntervalMs / 1000)} 秒`,
					`单次超时：${Math.round(cfg.timeoutMs / 1000)} 秒`,
					`每轮最多审阅：${cfg.maxReviewsPerTurn} 次`,
				];
				if (noAdvisor) lines.unshift("已被 --no-advisor 禁用");
				ctx.ui.notify(lines.join("\n"), "info");
				return;
			}
			ctx.ui.notify(
				"用法：/advisor [on|off|model [筛选]|mode tool|steps|time|every N|interval 秒|timeout 秒|status]",
				"warning",
			);
		},
	});

	pi.on("session_start", async (_event, ctx) => {
		currentCtx = ctx;
		noAdvisor = pi.getFlag("no-advisor") === true;
		const flag = pi.getFlag("advisor") === true;
		runEnabledByFlag = flag && !noAdvisor;
		reconstructSessionState(ctx);
		if (flag && !noAdvisor) sessionState = { ...sessionState, enabled: true };
		resetTurnCounters();
		stopTimedTurn();
		updateActiveTools(ctx);
		updateAdvisorStatus(ctx);
	});

	pi.on("session_tree", async (_event, ctx) => {
		currentCtx = ctx;
		reconstructSessionState(ctx);
		resetTurnCounters();
		updateActiveTools(ctx);
		updateAdvisorStatus(ctx);
	});

	pi.on("input", async (event) => {
		if (event.source === "extension") return;
		for (const controller of activeConsultCancels) {
			controller.abort(new Error("user input interrupted advisor"));
		}
	});

	pi.on("session_shutdown", async () => {
		stopTimedTurn();
		for (const controller of activeConsultCancels) controller.abort(new Error("session shutdown"));
		activeConsultCancels.clear();
		activeWaits.clear();
		if (statusTicker) {
			clearInterval(statusTicker);
			statusTicker = undefined;
		}
		currentCtx = undefined;
	});

	pi.on("before_agent_start", async (event, ctx) => {
		currentCtx = ctx;
		const isOwnReview =
			event.messageType === "custom" &&
			(event.message as { customType?: string }).customType === REVIEW_MESSAGE_TYPE;
		if (!isOwnReview) resetTurnCounters();
		updateActiveTools(ctx);
		updateAdvisorStatus(ctx);
	});

	pi.on("agent_start", async (_event, ctx) => {
		currentCtx = ctx;
		startTimedTurn(ctx);
	});

	pi.on("agent_end", async (_event, ctx) => {
		currentCtx = ctx;
		stopTimedTurn();
		updateAdvisorStatus(ctx);
	});

	pi.on("agent_settled", async (_event, ctx) => {
		currentCtx = ctx;
		stopTimedTurn();
		updateAdvisorStatus(ctx);
	});

	pi.on("turn_end", async (event, ctx) => {
		currentCtx = ctx;
		if (event.outcome !== "completed") return;
		turnSteps++;
		const cfg = effectiveConfig();
		if (!isAdvisorEnabled() || cfg.mode !== "steps") return;
		if (turnSteps % Math.max(1, cfg.reviewEverySteps) !== 0) return;
		if (reviewsThisTurn >= Math.max(1, cfg.maxReviewsPerTurn)) return;
		reviewsThisTurn++;

		const token = beginWait(ctx, cfg.timeoutMs);
		try {
			const result = await consultInterruptible({
				ctx,
				config: cfg,
				stage: "mid-work",
				signals: [ctx.signal],
				timeoutMs: cfg.timeoutMs,
			});
			recordUsage(result, "advisor step review");
			if (result.status === "aborted") return;
			const details = reviewDetails(result, "mid-work");
			if (result.status === "ok") {
				return {
					entries: [
						...event.entries,
						{
							type: "custom_message",
							customType: REVIEW_MESSAGE_TYPE,
							content: result.text,
							display: true,
							details,
						},
					],
					continue: result.verdict !== "ok",
				};
			}
			const data: AdvisorEntryData = { ...details, text: result.text };
			return {
				entries: [...event.entries, { type: "custom", customType: REVIEW_ENTRY_TYPE, data }],
			};
		} finally {
			endWait(token);
		}
	});

	pi.on("agent_before_settle", async (event, ctx) => {
		currentCtx = ctx;
		const cfg = effectiveConfig();
		if (!isAdvisorEnabled() || cfg.mode === "tool") return;
		if (event.outcome !== "completed") return;
		if (preDeliveryReviewed) return;
		preDeliveryReviewed = true;

		const token = beginWait(ctx, cfg.timeoutMs);
		try {
			const result = await consultInterruptible({
				ctx,
				config: cfg,
				stage: "pre-delivery",
				signals: [ctx.signal],
				timeoutMs: cfg.timeoutMs,
			});
			recordUsage(result, "advisor pre-delivery review");
			if (result.status === "aborted") return;
			const details = reviewDetails(result, "pre-delivery");
			if (result.status === "ok") {
				const verdict = result.verdict ?? "issues";
				if (verdict === "ok") {
					const data: AdvisorEntryData = { ...details, verdict: "ok", text: result.text };
					return {
						entries: [...event.entries, { type: "custom", customType: REVIEW_ENTRY_TYPE, data }],
					};
				}
				return {
					entries: [
						...event.entries,
						{
							type: "custom_message",
							customType: REVIEW_MESSAGE_TYPE,
							content: result.text,
							display: true,
							details: { ...details, verdict: "issues" },
						},
					],
					continue: true,
				};
			}
			const data: AdvisorEntryData = { ...details, text: result.text };
			return {
				entries: [...event.entries, { type: "custom", customType: REVIEW_ENTRY_TYPE, data }],
			};
		} finally {
			endWait(token);
		}
	});
}
