import type { AssistantMessage, ImageContent, Message, Model, TextContent, Usage } from "@earendil-works/pi-ai";
import { convertToLlm, type ExtensionContext } from "@earendil-works/pi-coding-agent";
import type { AdvisorConfig } from "./config.ts";
import { ADVISOR_SYSTEM_PROMPT, buildStageNote, type AdvisorStage } from "./prompt.ts";

const MAX_ADVISOR_OUTPUT_TOKENS = 4000;
const OMITTED_MARKER_TOKENS = 32;
const IMAGE_TOKEN_ESTIMATE = 800;

export type AdvisorResultStatus = "ok" | "timeout" | "unavailable" | "aborted";

export interface AdvisorResult {
	status: AdvisorResultStatus;
	text: string;
	model?: Model<any>;
	modelName: string;
	elapsedMs: number;
	usage?: Usage;
	errorMessage?: string;
	verdict?: "ok" | "issues";
	truncated?: boolean;
}

export interface ConsultAdvisorOptions {
	ctx: ExtensionContext;
	config: AdvisorConfig;
	stage: AdvisorStage;
	focus?: string;
	signals?: Array<AbortSignal | undefined>;
	timeoutMs?: number;
}

export function formatModelKey(model: Model<any>): string {
	return `${model.provider}/${model.id}`;
}

export function shortModelName(key: string): string {
	const slash = key.indexOf("/");
	return slash >= 0 ? key.slice(slash + 1) : key;
}

export function resolveAdvisorModel(
	ctx: ExtensionContext,
	key: string,
): { model?: Model<any>; error?: string } {
	const query = key.trim();
	if (!query) return { error: "未选择顾问模型" };

	const available = ctx.modelRegistry.getAvailable();
	const byAvailableKey = available.find((m) => formatModelKey(m) === query || m.id === query);
	if (byAvailableKey) return { model: byAvailableKey };

	const slash = query.indexOf("/");
	if (slash > 0) {
		const provider = query.slice(0, slash);
		const id = query.slice(slash + 1);
		const found = ctx.modelRegistry.find(provider, id);
		if (found) {
			if (available.some((m) => m.provider === found.provider && m.id === found.id)) return { model: found };
			return { error: `顾问模型 ${query} 未配置认证` };
		}
	}

	const byId = available.filter((m) => m.id === query);
	if (byId.length === 1) return { model: byId[0] };
	if (byId.length > 1) return { error: `模型 ${query} 属于多个提供方，请写成 provider/model` };
	return { error: `找不到可用的顾问模型 ${query}` };
}

function contentBlocks(content: unknown): (TextContent | ImageContent)[] {
	if (typeof content === "string") return [{ type: "text", text: content }];
	if (Array.isArray(content)) return content as (TextContent | ImageContent)[];
	return [];
}

function buildTranscript(ctx: ExtensionContext): { messages: Message[]; realUser: boolean[] } {
	const projection = ctx.sessionManager.buildSessionProjection();
	const messages: Message[] = [];
	const realUser: boolean[] = [];

	for (const original of projection.messages) {
		const rawRole = (original as { role?: string }).role;
		const rawCustomType = (original as { customType?: string }).customType;
		if (rawRole === "system") continue;

		if (rawRole === "custom" && rawCustomType === "advisor-review") {
			const rawContent = (original as { content?: unknown; timestamp?: number }).content;
			const timestamp = (original as { timestamp?: number }).timestamp ?? Date.now();
			messages.push({
				role: "user",
				content: [
					{
						type: "text",
						text: "[Earlier advisor review — this is your own earlier advice, not a requirement from the user. Follow up on it in part 3.]",
					},
					...contentBlocks(rawContent),
				],
				timestamp,
			});
			realUser.push(false);
			continue;
		}

		for (const message of convertToLlm([original])) {
			if (message.role === "system") continue;
			const cleaned = stripThinking(message);
			if (!cleaned) continue;
			messages.push(cleaned);
			realUser.push(rawRole === "user");
		}
	}

	// The in-progress assistant message that called the advisor tool is already in the
	// projection but has no tool result yet. Drop trailing assistant tool-call turns so
	// the advisor sees the conversation before the consultation, not a dangling call.
	const answeredToolCalls = new Set<string>();
	for (const message of messages) {
		if (message.role === "toolResult") answeredToolCalls.add(message.toolCallId);
	}
	while (messages.length > 0) {
		const last = messages[messages.length - 1];
		if (last.role !== "assistant" || !Array.isArray(last.content)) break;
		const toolCalls = (last.content as Array<Record<string, unknown>>).filter(
			(block) => block.type === "toolCall",
		);
		if (toolCalls.length === 0) break;
		if (!toolCalls.some((block) => !answeredToolCalls.has(String(block.id)))) break;
		messages.pop();
		realUser.pop();
	}

	return { messages, realUser };
}

function stripThinking(message: Message): Message | undefined {
	if (message.role !== "assistant" || !Array.isArray(message.content)) return message;
	const content = (message.content as Array<Record<string, unknown>>).filter((block) => block.type !== "thinking");
	if (content.length === 0) return undefined;
	return { ...message, content } as Message;
}

function stripImages(messages: Message[], acceptsImages: boolean): Message[] {
	if (acceptsImages) return messages;
	return messages.map((message) => {
		if (message.role === "assistant") return message;
		if (typeof message.content === "string") return message;
		let changed = false;
		const content = message.content.map((block) => {
			if (block.type === "image") {
				changed = true;
				return { type: "text" as const, text: "[image omitted: the advisor model does not accept image input]" };
			}
			return block;
		});
		return changed ? ({ ...message, content } as Message) : message;
	});
}

function estimateTokens(message: Message): number {
	let tokens = 8;
	if (typeof message.content === "string") return tokens + Math.ceil(message.content.length / 4);
	for (const block of message.content as Array<Record<string, unknown>>) {
		if (block.type === "text" && typeof block.text === "string") tokens += Math.ceil(block.text.length / 4);
		else if (block.type === "image") tokens += IMAGE_TOKEN_ESTIMATE;
		else if (block.type === "thinking" && typeof block.thinking === "string") {
			tokens += Math.ceil(block.thinking.length / 4);
		} else if (block.type === "toolCall") {
			tokens += Math.ceil(JSON.stringify(block.arguments ?? {}).length / 4) + 20;
		}
	}
	return tokens;
}

function truncateMessage(message: Message, maxTokens: number): Message {
	const maxChars = Math.max(200, Math.floor(maxTokens * 4));
	if (typeof message.content === "string") {
		if (message.content.length <= maxChars) return message;
		return {
			...message,
			content: `${message.content.slice(0, maxChars)}\n…[truncated for advisor]`,
		} as Message;
	}
	if (!Array.isArray(message.content)) return message;

	let remaining = maxChars;
	let changed = false;
	const content: unknown[] = [];
	for (const block of message.content as Array<Record<string, unknown>>) {
		if (block.type === "text" || block.type === "thinking") {
			const field = block.type === "text" ? "text" : "thinking";
			const value = typeof block[field] === "string" ? (block[field] as string) : "";
			if (remaining <= 0) {
				changed = true;
				continue;
			}
			if (value.length > remaining) {
				content.push({ ...block, [field]: `${value.slice(0, remaining)}\n…[truncated for advisor]` });
				remaining = 0;
				changed = true;
			} else {
				content.push(block);
				remaining -= value.length;
			}
		} else {
			content.push(block);
		}
	}
	if (content.length === 0) content.push({ type: "text", text: "[message truncated for advisor]" });
	return changed ? ({ ...message, content } as Message) : message;
}

function trimTranscript(messages: Message[], realUser: boolean[], budget: number): Message[] {
	const total = messages.reduce((sum, message) => sum + estimateTokens(message), 0);
	if (total <= budget) return messages;

	let firstIndex = realUser.findIndex(Boolean);
	if (firstIndex === -1) firstIndex = messages.findIndex((message) => message.role === "user");
	if (firstIndex === -1) firstIndex = 0;

	const first = messages[firstIndex];
	const firstTokens = estimateTokens(first);
	const firstReserve = Math.min(firstTokens, Math.floor(budget / 2));
	const tailBudget = Math.max(1, budget - firstReserve - OMITTED_MARKER_TOKENS);

	const tail: Message[] = [];
	let used = 0;
	let start = messages.length;
	for (let index = messages.length - 1; index > firstIndex; index--) {
		const tokens = estimateTokens(messages[index]);
		if (tail.length > 0 && used + tokens > tailBudget) break;
		const message = tail.length === 0 && tokens > tailBudget ? truncateMessage(messages[index], tailBudget) : messages[index];
		tail.unshift(message);
		used += estimateTokens(message);
		start = index;
	}

	if (tail.length === 0) return [truncateMessage(first, budget)];

	if (tail[0].role === "toolResult") {
		while (start > firstIndex + 1) {
			start--;
			tail.unshift(messages[start]);
			if (messages[start].role !== "toolResult") break;
		}
		while (tail.length > 0 && tail[0].role === "toolResult") {
			tail.shift();
			start++;
		}
	}
	if (tail.length === 0) return [truncateMessage(first, budget)];

	const dropped = Math.max(0, start - firstIndex - 1);
	if (dropped === 0) {
		const tailTokens = tail.reduce((sum, message) => sum + estimateTokens(message), 0);
		return [truncateMessage(first, Math.max(1, budget - tailTokens)), ...tail];
	}

	const marker: Message = {
		role: "user",
		content: [
			{
				type: "text",
				text: `[Conversation omitted for length: ${dropped} earlier message${dropped === 1 ? "" : "s"} between the user's first request and the most recent messages were left out because the advisor model's context is limited.]`,
			},
		],
		timestamp: Date.now(),
	};
	return [firstTokens > firstReserve ? truncateMessage(first, firstReserve) : first, marker, ...tail];
}

function buildAdvisorContext(
	ctx: ExtensionContext,
	model: Model<any>,
	stage: AdvisorStage,
	focus?: string,
): { systemPrompt: string; messages: Message[] } {
	const { messages, realUser } = buildTranscript(ctx);
	const withoutImages = stripImages(messages, model.input.includes("image"));
	const contextWindow = model.contextWindow > 0 ? model.contextWindow : 8000;
	const budget = Math.max(1000, Math.floor(contextWindow / 2) - MAX_ADVISOR_OUTPUT_TOKENS);
	const trimmed = trimTranscript(withoutImages, realUser, budget);
	const stageMessage: Message = {
		role: "user",
		content: [{ type: "text", text: buildStageNote(stage, focus) }],
		timestamp: Date.now(),
	};
	return { systemPrompt: ADVISOR_SYSTEM_PROMPT, messages: [...trimmed, stageMessage] };
}

function extractText(message: AssistantMessage): string {
	return message.content
		.filter((block): block is TextContent => block.type === "text")
		.map((block) => block.text)
		.join("\n")
		.trim();
}

function parseVerdict(text: string): { text: string; verdict?: "ok" | "issues" } {
	const lines = text.split(/\r?\n/);
	const index = lines.findIndex((line) => line.trim().length > 0);
	if (index === -1) return { text };
	const cleaned = lines[index]
		.trim()
		.replace(/^[\s*_`>#-]+/, "")
		.replace(/[\s*_`]+$/, "");
	const match = cleaned.match(/^VERDICT\s*:\s*(OK|ISSUES)\b[.:]?$/i);
	if (!match) return { text };
	const verdict = match[1].toUpperCase() === "OK" ? "ok" : "issues";
	lines.splice(index, 1);
	while (lines.length > 0 && lines[0].trim() === "") lines.shift();
	return { text: lines.join("\n").trim(), verdict };
}

function hasUsage(usage: Usage | undefined): usage is Usage {
	return (
		!!usage &&
		(usage.input > 0 || usage.output > 0 || usage.cacheRead > 0 || usage.cacheWrite > 0 || usage.totalTokens > 0)
	);
}

function timeoutText(timeoutMs: number): string {
	return `顾问未及时答复（等待超过 ${Math.max(1, Math.round(timeoutMs / 1000))} 秒）。请根据当前信息自行判断并继续，不要等待顾问。`;
}

function unavailableText(reason: string): string {
	return `顾问不可用：${reason}。不要代替顾问作答，请按自己的判断继续。`;
}

type RaceOutcome = { ok: true; message: AssistantMessage } | { ok: false };

async function awaitResultOrAbort(promise: Promise<AssistantMessage>, signal: AbortSignal): Promise<RaceOutcome> {
	if (signal.aborted) return { ok: false };
	return await new Promise<RaceOutcome>((resolve, reject) => {
		let settled = false;
		const onAbort = () => {
			if (settled) return;
			settled = true;
			signal.removeEventListener("abort", onAbort);
			resolve({ ok: false });
		};
		signal.addEventListener("abort", onAbort, { once: true });
		promise.then(
			(message) => {
				if (settled) return;
				settled = true;
				signal.removeEventListener("abort", onAbort);
				resolve({ ok: true, message });
			},
			(error) => {
				if (settled) return;
				settled = true;
				signal.removeEventListener("abort", onAbort);
				reject(error);
			},
		);
	});
}

export async function consultAdvisor(options: ConsultAdvisorOptions): Promise<AdvisorResult> {
	const { ctx, config, stage } = options;
	const timeoutMs = options.timeoutMs ?? config.timeoutMs;
	const startedAt = Date.now();
	const fallbackName = shortModelName(config.model);
	const resolved = resolveAdvisorModel(ctx, config.model);
	if (!resolved.model) {
		return {
			status: "unavailable",
			text: unavailableText(resolved.error ?? "未选择顾问模型"),
			modelName: fallbackName,
			elapsedMs: Date.now() - startedAt,
			errorMessage: resolved.error,
		};
	}

	const model = resolved.model;
	const modelName = model.id || fallbackName;
	const externalSignals = (options.signals ?? []).filter((signal): signal is AbortSignal => !!signal);

	if (externalSignals.some((signal) => signal.aborted)) {
		return {
			status: "aborted",
			text: "顾问咨询已取消。",
			model,
			modelName,
			elapsedMs: Date.now() - startedAt,
		};
	}

	const timeoutController = new AbortController();
	let timeoutFired = false;
	const timer = setTimeout(() => {
		timeoutFired = true;
		timeoutController.abort(new Error("advisor timeout"));
	}, timeoutMs);

	const combined = AbortSignal.any([...externalSignals, timeoutController.signal]);
	const isExternalAbort = () => externalSignals.some((signal) => signal.aborted);
	const isTimeout = () => timeoutFired && !isExternalAbort();

	try {
		const context = buildAdvisorContext(ctx, model, stage, options.focus);
		const stream = ctx.modelRegistry.streamSimple(model, context, {
			reasoning: config.reasoning,
			maxTokens: MAX_ADVISOR_OUTPUT_TOKENS,
			signal: combined,
		});
		const outcome = await awaitResultOrAbort(stream.result(), combined);
		const elapsedMs = Date.now() - startedAt;

		if (!outcome.ok) {
			if (isTimeout()) {
				return {
					status: "timeout",
					text: timeoutText(timeoutMs),
					model,
					modelName,
					elapsedMs,
				};
			}
			return {
				status: "aborted",
				text: "顾问咨询已取消。",
				model,
				modelName,
				elapsedMs,
			};
		}

		const message = outcome.message;
		const usage = hasUsage(message.usage) ? message.usage : undefined;

		if (message.stopReason === "aborted") {
			if (isTimeout()) {
				return {
					status: "timeout",
					text: timeoutText(timeoutMs),
					model,
					modelName,
					elapsedMs,
					usage,
				};
			}
			return {
				status: "aborted",
				text: "顾问咨询已取消。",
				model,
				modelName,
				elapsedMs,
				usage,
			};
		}

		if (message.stopReason === "error") {
			const reason = message.errorMessage ?? "请求失败";
			return {
				status: "unavailable",
				text: unavailableText(reason),
				model,
				modelName,
				elapsedMs,
				usage,
				errorMessage: reason,
			};
		}

		const expectVerdict = stage !== "tool";
		let extracted = extractText(message);
		let verdict: "ok" | "issues" | undefined;
		if (expectVerdict) {
			const parsed = parseVerdict(extracted);
			extracted = parsed.text;
			verdict = parsed.verdict;
		}
		if (!extracted) {
			extracted = verdict === "ok" ? "顾问确认一切正常。" : "（顾问没有返回文字建议。）";
		}

		let truncated = false;
		if (message.stopReason === "length") {
			truncated = true;
			extracted += "\n\n[顾问建议达到输出上限，以上为已写出的部分。]";
		}

		return {
			status: "ok",
			text: extracted,
			model,
			modelName,
			elapsedMs,
			usage,
			verdict,
			truncated,
		};
	} catch (error) {
		if (isTimeout()) {
			return {
				status: "timeout",
				text: timeoutText(timeoutMs),
				model,
				modelName,
				elapsedMs: Date.now() - startedAt,
			};
		}
		if (isExternalAbort()) {
			return {
				status: "aborted",
				text: "顾问咨询已取消。",
				model,
				modelName,
				elapsedMs: Date.now() - startedAt,
			};
		}
		const reason = error instanceof Error ? error.message : String(error);
		return {
			status: "unavailable",
			text: unavailableText(reason),
			model,
			modelName,
			elapsedMs: Date.now() - startedAt,
			errorMessage: reason,
		};
	} finally {
		clearTimeout(timer);
	}
}
