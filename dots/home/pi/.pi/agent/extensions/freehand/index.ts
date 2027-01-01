/**
 * Freehand - model-managed context for long sessions.
 *
 * The model gets a small context-management API only when the context window
 * starts to fill. It can pin compact notes, omit stale entries, restore them,
 * fetch archived text, and write a replacement summary. Edits are persisted as
 * native context_edit entries at turn_end so branches and session resume work.
 */

import type { AgentMessage } from "@earendil-works/pi-agent-core";
import { StringEnum } from "@earendil-works/pi-ai";
import {
	type ContextEditableContent,
	type ContextEditEntry,
	type ExtensionAPI,
	type ExtensionContext,
	estimateTokens,
	type SessionEntry,
} from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const STATE_TYPE = "freehand-state";
const MEMORY_MESSAGE_TYPE = "freehand-memory";

const TOOL_NAMES = [
	"freehand_list",
	"freehand_note",
	"freehand_forget",
	"freehand_restore",
	"freehand_fetch",
	"freehand_summarize",
] as const;

const ACTIVATE_RATIO = 0.45;
const DEACTIVATE_RATIO = 0.3;
const REMINDER_RATIO = 0.6;
const HARD_TRIM_RATIO = 0.8;
const TRIM_TARGET_RATIO = 0.68;
const KEEP_RECENT_TOOL_RESULTS = 4;
const MIN_TRIM_CHARS = 800;

const MAX_NOTE_KEY_CHARS = 64;
const MAX_NOTE_CHARS = 4000;
const MAX_TOTAL_NOTE_CHARS = 12000;
const MAX_NOTE_COUNT = 16;
const MAX_EDITS_PER_TURN = 24;
const MAX_PREVIEW_CHARS = 140;
const MAX_FETCH_CHARS = 12000;
const MAX_FETCH_MATCHES = 8;
const SYSTEM_TOOL_TOKEN_ALLOWANCE = 1000;

interface Note {
	text: string;
	updatedAt: number;
}

interface PendingEdit {
	targetId: string;
	replacement: ContextEditEntry["replacement"];
}

type AnyEntry = Record<string, unknown> & {
	type?: string;
	id?: string;
	customType?: string;
	data?: unknown;
	message?: unknown;
	content?: unknown;
	summary?: string;
	targetId?: string;
	replacement?: unknown;
};

interface ContextStatus {
	tokens: number;
	contextWindow: number;
	percent: number;
}

function formatTokens(count: number): string {
	if (count < 1000) return count.toString();
	if (count < 10000) return `${(count / 1000).toFixed(1)}k`;
	if (count < 1000000) return `${Math.round(count / 1000)}k`;
	return `${(count / 1000000).toFixed(2)}M`;
}

function contentToText(content: unknown): string {
	if (typeof content === "string") return content;
	if (!Array.isArray(content)) return "";

	const parts: string[] = [];
	for (const block of content) {
		if (!block || typeof block !== "object") continue;
		const b = block as Record<string, unknown>;
		if (b.type === "text" && typeof b.text === "string") {
			parts.push(b.text);
		} else if (b.type === "image") {
			parts.push("[image]");
		} else if (b.type === "toolCall" && typeof b.name === "string") {
			let args = "{}";
			try {
				args = JSON.stringify(b.arguments ?? {});
			} catch {
				args = "[unserializable]";
			}
			parts.push(`[toolCall] ${b.name}(${args})`);
		}
	}
	return parts.join("\n");
}

function entryRole(entry: SessionEntry): string {
	if (entry.type === "message") {
		const role = (entry as AnyEntry).message;
		if (role && typeof role === "object") {
			const r = (role as Record<string, unknown>).role;
			if (typeof r === "string") return r;
		}
		return "message";
	}
	if (entry.type === "custom_message") return "custom";
	return entry.type;
}

function describeEntry(entry: SessionEntry): string {
	const raw = entry as AnyEntry;
	switch (entry.type) {
		case "message": {
			const message = raw.message as Record<string, unknown> | undefined;
			if (!message) return "";
			const role = typeof message.role === "string" ? message.role : "message";
			const body = contentToText(message.content);
			if (role === "toolResult") {
				const toolName = typeof message.toolName === "string" ? message.toolName : "tool";
				const err = message.isError === true ? " [error]" : "";
				return `[toolResult ${toolName}${err}]\n${body}`;
			}
			return `[${role}]\n${body}`;
		}
		case "custom_message": {
			const customType = typeof raw.customType === "string" ? raw.customType : "custom";
			return `[custom ${customType}]\n${contentToText(raw.content)}`;
		}
		case "compaction":
			return `[compaction summary]\n${typeof raw.summary === "string" ? raw.summary : ""}`;
		case "branch_summary":
			return `[branch summary]\n${typeof raw.summary === "string" ? raw.summary : ""}`;
		case "context_edit": {
			const targetId = typeof raw.targetId === "string" ? raw.targetId : "?";
			const replacement = raw.replacement as { content?: unknown } | null | undefined;
			if (replacement == null) return `[context_edit] omit ${targetId}`;
			return `[context_edit] replace ${targetId}\n${contentToText(replacement.content)}`;
		}
		default:
			return "";
	}
}

function previewText(text: string, maxChars = MAX_PREVIEW_CHARS): string {
	const oneLine = text.replace(/\s+/g, " ").trim();
	if (!oneLine) return "(empty)";
	return oneLine.length > maxChars ? `${oneLine.slice(0, maxChars)}…` : oneLine;
}

function truncateText(text: string, maxChars: number): string {
	if (text.length <= maxChars) return text;
	return `${text.slice(0, maxChars)}\n\n[truncated ${text.length - maxChars} chars]`;
}

function isEditableEntry(entry: SessionEntry): boolean {
	if (entry.type === "custom_message") return true;
	if (entry.type !== "message") return false;
	const message = (entry as AnyEntry).message as Record<string, unknown> | undefined;
	const role = message?.role;
	return role === "user" || role === "assistant" || role === "toolResult";
}

function originalEditableContent(entry: SessionEntry): ContextEditableContent | undefined {
	const raw = entry as AnyEntry;
	if (entry.type === "custom_message") return raw.content as ContextEditableContent;
	if (entry.type === "message") {
		const message = raw.message as Record<string, unknown> | undefined;
		if (message && (message.role === "user" || message.role === "assistant" || message.role === "toolResult")) {
			return message.content as ContextEditableContent;
		}
	}
	return undefined;
}

function isContextProducingEntry(entry: SessionEntry): boolean {
	return (
		entry.type === "message" ||
		entry.type === "custom_message" ||
		entry.type === "compaction" ||
		entry.type === "branch_summary"
	);
}

function estimateMessagesTokens(messages: AgentMessage[]): number {
	let total = 0;
	for (const message of messages) total += estimateTokens(message);
	return total;
}

function estimateTotalTokens(ctx: ExtensionContext, messages: AgentMessage[]): number {
	const promptTokens = Math.ceil(ctx.getSystemPrompt().length / 4);
	return estimateMessagesTokens(messages) + promptTokens + SYSTEM_TOOL_TOKEN_ALLOWANCE;
}

function getContextStatus(ctx: ExtensionContext): ContextStatus | undefined {
	const usage = ctx.getContextUsage();
	const contextWindow = usage?.contextWindow ?? ctx.model?.contextWindow;
	if (!contextWindow || contextWindow <= 0) return undefined;

	let tokens = usage?.tokens ?? null;
	if (tokens == null) {
		const projection = ctx.sessionManager.buildSessionProjection();
		tokens = estimateTotalTokens(ctx, projection.messages);
	}
	return { tokens, contextWindow, percent: tokens / contextWindow };
}

function buildProjectionMap(ctx: ExtensionContext) {
	const map = new Map<string, { sourceEntry: SessionEntry; messages: AgentMessage[] }>();
	for (const item of ctx.sessionManager.buildSessionProjection().entries) {
		map.set(item.sourceEntry.id, item);
	}
	return map;
}

function currentNotesChars(notes: Record<string, Note>): number {
	let total = 0;
	for (const note of Object.values(notes)) total += note.text.length;
	return total;
}

function validateNoteKey(key: string): string {
	const trimmed = key.trim();
	if (!trimmed) throw new Error("Note key must not be empty.");
	if (trimmed.length > MAX_NOTE_KEY_CHARS) {
		throw new Error(`Note key is too long (max ${MAX_NOTE_KEY_CHARS} chars).`);
	}
	if (trimmed === "__proto__" || trimmed === "constructor" || trimmed === "prototype") {
		throw new Error("That note key is not allowed.");
	}
	return trimmed;
}

function buildNextNotes(notes: Record<string, Note>, key: string, text: string): Record<string, Note> {
	if (!text.trim()) throw new Error("Note text must not be empty.");
	if (text.length > MAX_NOTE_CHARS) {
		throw new Error(`Note is too long (${text.length} chars, max ${MAX_NOTE_CHARS}). Split it or use a more compact summary.`);
	}
	const next = { ...notes, [key]: { text, updatedAt: Date.now() } };
	if (Object.keys(next).length > MAX_NOTE_COUNT) {
		throw new Error(`Too many notes (max ${MAX_NOTE_COUNT}). Delete an old note first.`);
	}
	const totalChars = currentNotesChars(next);
	if (totalChars > MAX_TOTAL_NOTE_CHARS) {
		throw new Error(
			`Pinned memory would be ${totalChars} chars (max ${MAX_TOTAL_NOTE_CHARS}). Shorten or delete notes first.`,
		);
	}
	return next;
}

function snippetAround(text: string, query: string, radius = 160): string {
	const index = text.toLowerCase().indexOf(query.toLowerCase());
	if (index < 0) return previewText(text, radius * 2);
	const start = Math.max(0, index - radius);
	const end = Math.min(text.length, index + query.length + radius);
	const slice = text.slice(start, end).replace(/\s+/g, " ");
	return `${start > 0 ? "…" : ""}${slice}${end < text.length ? "…" : ""}`;
}

export default function freehandExtension(pi: ExtensionAPI): void {
	let notes: Record<string, Note> = {};
	const pendingEdits = new Map<string, PendingEdit>();

	function reconstructState(ctx: ExtensionContext): void {
		let next: Record<string, Note> = {};
		for (const entry of ctx.sessionManager.getBranch()) {
			const raw = entry as AnyEntry;
			if (entry.type !== "custom" || raw.customType !== STATE_TYPE) continue;
			const data = raw.data as { notes?: Record<string, Note> } | undefined;
			if (!data || typeof data !== "object" || !data.notes || typeof data.notes !== "object") continue;
			next = {};
			for (const [key, value] of Object.entries(data.notes)) {
				if (value && typeof value.text === "string") {
					next[key] = {
						text: value.text,
						updatedAt: typeof value.updatedAt === "number" ? value.updatedAt : Date.now(),
					};
				}
			}
		}
		notes = next;
	}

	function persistState(): void {
		pi.appendEntry(STATE_TYPE, { notes });
	}

	function setFreehandTools(enabled: boolean): void {
		const active = new Set(pi.getActiveTools());
		let changed = false;
		for (const name of TOOL_NAMES) {
			if (enabled && !active.has(name)) {
				active.add(name);
				changed = true;
			} else if (!enabled && active.has(name)) {
				active.delete(name);
				changed = true;
			}
		}
		if (changed) pi.setActiveTools([...active]);
	}

	function updateStatusUi(ctx: ExtensionContext, status = getContextStatus(ctx)): void {
		if (!ctx.hasUI) return;
		const active = TOOL_NAMES.some((name) => pi.getActiveTools().includes(name));
		const noteCount = Object.keys(notes).length;
		if (!active && noteCount === 0) {
			ctx.ui.setStatus("freehand", undefined);
			return;
		}
		const percent = status ? `${Math.round(status.percent * 100)}%` : "?";
		ctx.ui.setStatus("freehand", `fh ${percent}${noteCount > 0 ? ` · ${noteCount}n` : ""}`);
	}

	function syncActivation(ctx: ExtensionContext): ContextStatus | undefined {
		const status = getContextStatus(ctx);
		if (!status || !Number.isFinite(status.percent)) return status;
		const activeNow = TOOL_NAMES.some((name) => pi.getActiveTools().includes(name));
		if (!activeNow && status.percent >= ACTIVATE_RATIO) {
			setFreehandTools(true);
		} else if (activeNow && status.percent < DEACTIVATE_RATIO) {
			setFreehandTools(false);
		}
		updateStatusUi(ctx, status);
		return status;
	}

	function queueContextEdit(ctx: ExtensionContext, targetId: string, replacement: ContextEditEntry["replacement"]): void {
		if (!pendingEdits.has(targetId) && pendingEdits.size >= MAX_EDITS_PER_TURN) {
			throw new Error(`Too many context edits in one turn (limit ${MAX_EDITS_PER_TURN}).`);
		}
		if (!ctx.sessionManager.getEntry(targetId)) {
			throw new Error(`Entry ${targetId} was not found.`);
		}
		pendingEdits.set(targetId, { targetId, replacement });
	}

	function validateForgetTargets(
		ctx: ExtensionContext,
		ids: string[],
	): { queued: string[]; skipped: string[] } {
		const unique = [...new Set(ids.map((id) => id.trim()).filter(Boolean))];
		if (unique.length === 0) throw new Error("No entry IDs provided.");

		const projection = buildProjectionMap(ctx);
		const queued: string[] = [];
		const skipped: string[] = [];

		for (const id of unique) {
			const item = projection.get(id);
			if (!item) {
				throw new Error(`Entry ${id} is not in the current projected context. Use freehand_list or freehand_fetch.`);
			}
			if (!isEditableEntry(item.sourceEntry)) {
				throw new Error(`Entry ${id} (${item.sourceEntry.type}) cannot be edited.`);
			}
			if (item.messages.length === 0 && !pendingEdits.has(id)) {
				skipped.push(id);
				continue;
			}
			queued.push(id);
		}

		let newCount = 0;
		for (const id of queued) if (!pendingEdits.has(id)) newCount++;
		if (pendingEdits.size + newCount > MAX_EDITS_PER_TURN) {
			throw new Error(`Too many context edits in one turn (limit ${MAX_EDITS_PER_TURN}).`);
		}
		return { queued, skipped };
	}

	function buildMemoryMessage(ctx: ExtensionContext, trimmedCount: number): AgentMessage | undefined {
		const noteList = Object.entries(notes);
		const status = getContextStatus(ctx);
		const hi = status !== undefined && status.percent >= REMINDER_RATIO;
		if (noteList.length === 0 && trimmedCount === 0 && !hi) return undefined;

		const lines: string[] = ["[freehand context manager]"];
		if (status) {
			lines.push(
				`Context usage: ${formatTokens(status.tokens)}/${formatTokens(status.contextWindow)} (${Math.round(status.percent * 100)}%).`,
			);
		}
		if (trimmedCount > 0) {
			lines.push(
				`Auto-trimmed ${trimmedCount} old tool result(s) for this request to stay under the hard limit. Use freehand_list and freehand_fetch to recover details.`,
			);
		}
		if (noteList.length > 0) {
			lines.push("", "Pinned memory (model-managed; keep concise):");
			for (const [key, note] of noteList) {
				lines.push(`- ${key}: ${note.text}`);
			}
		}
		if (hi || noteList.length > 0 || trimmedCount > 0) {
			lines.push(
				"",
				"Use freehand_list to inspect entry IDs, freehand_forget to omit stale context, freehand_restore to bring an entry back, and freehand_fetch to read archived text.",
			);
		}

		return {
			role: "custom",
			customType: MEMORY_MESSAGE_TYPE,
			content: [{ type: "text", text: lines.join("\n") }],
			display: false,
			timestamp: Date.now(),
		} as unknown as AgentMessage;
	}

	function trimOldToolResults(
		messages: AgentMessage[],
		contextWindow: number,
		currentTokens: number,
	): { messages: AgentMessage[]; count: number } {
		const targetTokens = Math.floor(contextWindow * TRIM_TARGET_RATIO);
		const messageTokens = estimateMessagesTokens(messages);
		const overhead = Math.max(0, currentTokens - messageTokens);
		let out = messages.slice();
		let total = overhead + messageTokens;
		if (total <= targetTokens) return { messages: out, count: 0 };

		let count = 0;
		let seenToolResults = 0;
		for (let i = out.length - 1; i >= 0; i--) {
			if (total <= targetTokens) break;
			const message = out[i] as Record<string, unknown>;
			if (message.role !== "toolResult") continue;
			seenToolResults++;
			if (seenToolResults <= KEEP_RECENT_TOOL_RESULTS) continue;
			const text = contentToText(message.content);
			if (text.length < MIN_TRIM_CHARS) continue;

			const toolName = typeof message.toolName === "string" ? message.toolName : "tool";
			const replacement = [
				{
					type: "text",
					text: `[freehand auto-trimmed older ${toolName} result. Use freehand_list and freehand_fetch to recover full content. Preview: ${previewText(text, 200)}]`,
				},
			];
			const copy = { ...message, content: replacement };
			out = [...out.slice(0, i), copy as unknown as AgentMessage, ...out.slice(i + 1)];
			total = overhead + estimateMessagesTokens(out);
			count++;
		}
		return { messages: out, count };
	}

	pi.on("session_start", async (_event, ctx) => {
		reconstructState(ctx);
		pendingEdits.clear();
		syncActivation(ctx);
	});

	pi.on("session_tree", async (_event, ctx) => {
		reconstructState(ctx);
		pendingEdits.clear();
		syncActivation(ctx);
	});

	pi.on("before_agent_start", async (_event, ctx) => {
		pendingEdits.clear();
		syncActivation(ctx);
	});

	pi.on("turn_start", async (_event, _ctx) => {
		pendingEdits.clear();
	});

	pi.on("context", async (event, ctx) => {
		let messages = event.messages;
		let trimmedCount = 0;

		const status = getContextStatus(ctx);
		const contextWindow = status?.contextWindow ?? ctx.model?.contextWindow;
		if (contextWindow && contextWindow > 0) {
			const currentTokens = status?.tokens ?? estimateTotalTokens(ctx, messages);
			if (currentTokens / contextWindow >= HARD_TRIM_RATIO) {
				const trimmed = trimOldToolResults(messages, contextWindow, currentTokens);
				messages = trimmed.messages;
				trimmedCount = trimmed.count;
			}
		}

		const memory = buildMemoryMessage(ctx, trimmedCount);
		if (!memory) return;
		return { messages: [...messages, memory] };
	});

	pi.on("turn_end", async (event, ctx) => {
		syncActivation(ctx);
		if (pendingEdits.size === 0) return;
		const drafts = [...pendingEdits.values()].map(
			(edit): { type: "context_edit"; targetId: string; replacement: ContextEditEntry["replacement"] } => ({
				type: "context_edit",
				targetId: edit.targetId,
				replacement: edit.replacement,
			}),
		);
		pendingEdits.clear();
		return { entries: [...event.entries, ...drafts] };
	});

	pi.registerTool({
		name: "freehand_list",
		label: "List Context",
		description:
			"List the current projected context entries with their entry IDs, roles, estimated token sizes, and previews. Use the IDs with freehand_forget, freehand_restore, or freehand_fetch.",
		promptSnippet: "Inspect context entries, IDs, sizes, and current usage",
		promptGuidelines: [
			"Use freehand_list before deciding what to remove; use the returned entry IDs with other freehand tools.",
		],
		parameters: Type.Object({
			limit: Type.Optional(Type.Number({ description: "Maximum number of entries to show (default 80, max 200)." })),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const limit = Math.max(1, Math.min(200, Math.floor(params.limit ?? 80)));
			const projection = ctx.sessionManager.buildSessionProjection();
			const rows: string[] = [];
			for (const item of projection.entries) {
				const entry = item.sourceEntry;
				if (!isContextProducingEntry(entry) && !isEditableEntry(entry)) continue;
				const messages = item.messages;
				const omitted = messages.length === 0 && isEditableEntry(entry);
				if (messages.length === 0 && !omitted) continue;
				const tokens = estimateMessagesTokens(messages);
				const currentText = messages.map((message) => contentToText((message as Record<string, unknown>).content)).join("\n");
				const preview = omitted ? "(omitted)" : previewText(currentText || describeEntry(entry));
				rows.push(
					`${entry.id}  ${entryRole(entry).padEnd(10)}  ${String(tokens).padStart(6)} tok  ${preview}`,
				);
			}

			const shown = rows.length > limit ? rows.slice(-limit) : rows;
			const status = getContextStatus(ctx);
			const lines: string[] = [];
			if (status) {
				lines.push(
					`Context: ${formatTokens(status.tokens)}/${formatTokens(status.contextWindow)} tokens (${Math.round(status.percent * 100)}%)`,
				);
			}
			const noteCount = Object.keys(notes).length;
			lines.push(`Pinned memory: ${noteCount} note(s), ${currentNotesChars(notes)} chars`);
			if (rows.length > shown.length) {
				lines.push(`Showing last ${shown.length} of ${rows.length} entries. Use freehand_fetch with a query to search older content.`);
			}
			lines.push("Entry ID   Role        Size       Preview");
			lines.push(...shown);
			if (shown.length === 0) lines.push("(no context entries)");
			return { content: [{ type: "text", text: lines.join("\n") }], details: {} };
		},
	});

	pi.registerTool({
		name: "freehand_note",
		label: "Pin Memory Note",
		description:
			"Set, delete, or clear durable pinned notes. Notes are injected into every request and survive compaction, so keep them short and factual.",
		promptSnippet: "Maintain compact durable notes that survive compaction",
		promptGuidelines: [
			"Use freehand_note to preserve key facts, decisions, and constraints; never use it to drop explicit user requirements.",
		],
		parameters: Type.Object({
			action: StringEnum(["set", "delete", "clear"] as const),
			key: Type.Optional(Type.String({ description: "Note key (required for set and delete)." })),
			text: Type.Optional(Type.String({ description: "Note text (required for set)." })),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			if (params.action === "clear") {
				notes = {};
				persistState();
				updateStatusUi(ctx);
				return { content: [{ type: "text", text: "Cleared all pinned notes." }], details: {} };
			}
			if (!params.key) throw new Error("`key` is required.");
			const key = validateNoteKey(params.key);
			if (params.action === "delete") {
				if (!Object.hasOwn(notes, key)) {
					return { content: [{ type: "text", text: `No note named ${key}.` }], details: {} };
				}
				const next = { ...notes };
				delete next[key];
				notes = next;
				persistState();
				updateStatusUi(ctx);
				return { content: [{ type: "text", text: `Deleted note ${key}.` }], details: {} };
			}

			if (params.text === undefined) throw new Error("`text` is required for set.");
			notes = buildNextNotes(notes, key, params.text);
			persistState();
			updateStatusUi(ctx);
			return {
				content: [
					{
						type: "text",
						text: `Saved note ${key}. Pinned memory: ${Object.keys(notes).length} note(s), ${currentNotesChars(notes)}/${MAX_TOTAL_NOTE_CHARS} chars.`,
					},
				],
				details: {},
			};
		},
	});

	pi.registerTool({
		name: "freehand_forget",
		label: "Forget Context Entries",
		description:
			"Omit context entries from future model requests by ID. The raw history is preserved and can be restored with freehand_restore or read with freehand_fetch. Edits apply at the end of this turn.",
		promptSnippet: "Omit stale context entries by ID (reversible)",
		promptGuidelines: [
			"Use freehand_forget to omit stale tool outputs or superseded messages after inspecting IDs with freehand_list.",
		],
		parameters: Type.Object({
			ids: Type.Array(Type.String(), { description: "Context entry IDs to omit." }),
			reason: Type.Optional(Type.String({ description: "Short reason for the omission (for the transcript)." })),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const { queued, skipped } = validateForgetTargets(ctx, params.ids);
			for (const id of queued) queueContextEdit(ctx, id, null);
			const parts: string[] = [];
			if (queued.length > 0) parts.push(`Queued omission for ${queued.length} entr${queued.length === 1 ? "y" : "ies"}: ${queued.join(", ")}.`);
			if (skipped.length > 0) parts.push(`Already omitted or empty: ${skipped.join(", ")}.`);
			parts.push("Edits apply at the end of this turn. Use freehand_restore to bring one back.");
			return { content: [{ type: "text", text: parts.join("\n") }], details: {} };
		},
	});

	pi.registerTool({
		name: "freehand_restore",
		label: "Restore Context Entries",
		description:
			"Restore previously omitted context entries by ID to their original content. Entries hidden by compaction cannot be restored this way; use freehand_fetch to read them.",
		promptSnippet: "Restore an omitted context entry by ID",
		promptGuidelines: [
			"Use freehand_restore when previously omitted context turns out to be needed again.",
		],
		parameters: Type.Object({
			ids: Type.Array(Type.String(), { description: "Context entry IDs to restore." }),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const unique = [...new Set(params.ids.map((id) => id.trim()).filter(Boolean))];
			if (unique.length === 0) throw new Error("No entry IDs provided.");
			const projection = buildProjectionMap(ctx);
			const restores: { id: string; content: ContextEditableContent }[] = [];
			let newCount = 0;
			for (const id of unique) {
				const item = projection.get(id);
				if (!item) {
					throw new Error(
						`Entry ${id} is not in the current projected context (it may be hidden by compaction). Use freehand_fetch to read its text.`,
					);
				}
				if (!isEditableEntry(item.sourceEntry)) throw new Error(`Entry ${id} (${item.sourceEntry.type}) cannot be restored.`);
				const content = originalEditableContent(item.sourceEntry);
				if (content === undefined) throw new Error(`Entry ${id} has no restorable content.`);
				restores.push({ id, content });
				if (!pendingEdits.has(id)) newCount++;
			}
			if (pendingEdits.size + newCount > MAX_EDITS_PER_TURN) {
				throw new Error(`Too many context edits in one turn (limit ${MAX_EDITS_PER_TURN}).`);
			}
			for (const restore of restores) queueContextEdit(ctx, restore.id, { content: restore.content });
			return {
				content: [
					{
						type: "text",
						text: `Queued restore for ${restores.length} entr${restores.length === 1 ? "y" : "ies"}: ${restores.map((r) => r.id).join(", ")}. Applies at the end of this turn.`,
					},
				],
				details: {},
			};
		},
	});

	pi.registerTool({
		name: "freehand_fetch",
		label: "Fetch Archived Context",
		description:
			"Read the full text of a context entry by ID, or search the raw session branch for entries matching a query. Works even for omitted or compacted entries because raw history is preserved.",
		promptSnippet: "Read an omitted/compacted entry by ID or search raw history",
		promptGuidelines: [
			"Use freehand_fetch to recover details from omitted or compacted entries instead of guessing.",
		],
		parameters: Type.Object({
			id: Type.Optional(Type.String({ description: "Entry ID to read." })),
			query: Type.Optional(Type.String({ description: "Case-insensitive text to search in the raw branch." })),
			limit: Type.Optional(Type.Number({ description: "Maximum matches for query search (default 8, max 20)." })),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			if (params.id) {
				const entry = ctx.sessionManager.getEntry(params.id) ?? ctx.sessionManager.getBranch().find((e) => e.id === params.id);
				if (!entry) throw new Error(`Entry ${params.id} was not found.`);
				const text = describeEntry(entry);
				if (!text.trim()) throw new Error(`Entry ${params.id} (${entry.type}) has no readable text.`);
				return {
					content: [{ type: "text", text: `Entry ${entry.id} (${entry.type}):\n${truncateText(text, MAX_FETCH_CHARS)}` }],
					details: {},
				};
			}

			const query = params.query?.trim();
			if (!query) throw new Error("Provide either `id` or `query`.");
			const limit = Math.max(1, Math.min(20, Math.floor(params.limit ?? MAX_FETCH_MATCHES)));
			const matches: string[] = [];
			for (const entry of ctx.sessionManager.getBranch()) {
				if (!isContextProducingEntry(entry) && entry.type !== "custom_message") continue;
				const text = describeEntry(entry);
				if (!text || !text.toLowerCase().includes(query.toLowerCase())) continue;
				matches.push(`${entry.id}  ${entryRole(entry).padEnd(10)}  ${snippetAround(text, query)}`);
				if (matches.length >= limit) break;
			}
			if (matches.length === 0) {
				return { content: [{ type: "text", text: `No entries in the raw branch matched "${query}".` }], details: {} };
			}
			return {
				content: [
					{
						type: "text",
						text: `Matches for "${query}" (${matches.length} shown):\n${matches.join("\n")}`,
					},
				],
				details: {},
			};
		},
	});

	pi.registerTool({
		name: "freehand_summarize",
		label: "Summarize Context",
		description:
			"Write a compact summary into pinned memory and optionally omit the entries it replaces. This is the model-driven alternative to a mechanical compaction.",
		promptSnippet: "Write a summary note and optionally forget replaced entries",
		promptGuidelines: [
			"Use freehand_summarize to replace a cluster of old entries with a compact summary; keep user requirements and next steps in the summary.",
		],
		parameters: Type.Object({
			summary: Type.String({ description: "Compact summary to keep in pinned memory." }),
			key: Type.Optional(Type.String({ description: "Note key (default: summary)." })),
			forget_ids: Type.Optional(Type.Array(Type.String(), { description: "Entry IDs replaced by this summary." })),
		}),
		defaultActive: false,
		executionMode: "sequential",
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const key = validateNoteKey(params.key ?? "summary");
			const nextNotes = buildNextNotes(notes, key, params.summary);

			const forgetIds = params.forget_ids ?? [];
			let queued: string[] = [];
			let skipped: string[] = [];
			if (forgetIds.length > 0) {
				const validated = validateForgetTargets(ctx, forgetIds);
				queued = validated.queued;
				skipped = validated.skipped;
			}

			notes = nextNotes;
			persistState();
			for (const id of queued) queueContextEdit(ctx, id, null);
			updateStatusUi(ctx);

			const lines = [
				`Saved summary note ${key}. Pinned memory: ${Object.keys(notes).length} note(s), ${currentNotesChars(notes)}/${MAX_TOTAL_NOTE_CHARS} chars.`,
			];
			if (queued.length > 0) lines.push(`Queued omission for ${queued.length} entr${queued.length === 1 ? "y" : "ies"}: ${queued.join(", ")}.`);
			if (skipped.length > 0) lines.push(`Already omitted or empty: ${skipped.join(", ")}.`);
			if (queued.length > 0) lines.push("Edits apply at the end of this turn.");
			return { content: [{ type: "text", text: lines.join("\n") }], details: {} };
		},
	});
}
