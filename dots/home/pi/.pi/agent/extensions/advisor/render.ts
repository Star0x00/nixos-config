import type { AgentToolResult } from "@earendil-works/pi-agent-core";
import type { ImageContent, TextContent } from "@earendil-works/pi-ai";
import {
	type EntryRenderer,
	getMarkdownTheme,
	type MessageRenderer,
	type Theme,
	type ToolRenderResultOptions,
} from "@earendil-works/pi-coding-agent";
import { Box, Container, Markdown, Spacer, Text } from "@earendil-works/pi-tui";
import type { AdvisorResultStatus } from "./advisor.ts";

export interface AdvisorToolDetails {
	status: "pending" | AdvisorResultStatus;
	modelName: string;
	elapsedMs: number;
	timeoutMs?: number;
	focus?: string;
	stage?: string;
	errorMessage?: string;
	verdict?: "ok" | "issues";
}

export interface AdvisorReviewDetails {
	status: AdvisorResultStatus;
	modelName: string;
	elapsedMs: number;
	stage: string;
	verdict?: "ok" | "issues";
	errorMessage?: string;
}

export interface AdvisorEntryData extends AdvisorReviewDetails {
	text?: string;
}

export function formatElapsed(ms: number): string {
	const seconds = ms / 1000;
	if (seconds < 10) return `${seconds.toFixed(1)}s`;
	if (seconds < 60) return `${Math.round(seconds)}s`;
	const minutes = Math.floor(seconds / 60);
	const rest = Math.round(seconds % 60);
	return `${minutes}m ${rest}s`;
}

export function waitingText(elapsedMs: number, timeoutMs: number): string {
	let text = "等待顾问";
	if (elapsedMs >= 15000) text += ` · 已等待 ${Math.round(elapsedMs / 1000)}s`;
	if (elapsedMs >= 35000) {
		text += ` · 上限 ${Math.max(1, Math.round(timeoutMs / 1000))}s · 发消息可打断`;
	}
	return text;
}

function resultText(content: string | (TextContent | ImageContent)[]): string {
	if (typeof content === "string") return content;
	return content
		.filter((block): block is TextContent => block.type === "text")
		.map((block) => block.text)
		.join("\n");
}

function statusDisplay(status: AdvisorResultStatus | "pending", theme: Theme): { icon: string; label: string } {
	switch (status) {
		case "ok":
			return { icon: theme.fg("success", "✓"), label: "顾问已回复" };
		case "timeout":
			return { icon: theme.fg("warning", "⚠"), label: "顾问超时" };
		case "unavailable":
			return { icon: theme.fg("error", "✗"), label: "顾问不可用" };
		case "aborted":
			return { icon: theme.fg("dim", "⊘"), label: "顾问已取消" };
		default:
			return { icon: theme.fg("muted", "⏳"), label: "等待顾问" };
	}
}

export function renderAdvisorCall(
	args: { focus?: string },
	theme: Theme,
	context: { lastComponent?: unknown },
	modelLabel: string,
): Text {
	const text = (context.lastComponent as Text | undefined) ?? new Text("", 0, 0);
	let line = theme.fg("toolTitle", theme.bold("咨询顾问")) + theme.fg("accent", ` · ${modelLabel}`);
	if (args.focus) {
		const preview = args.focus.length > 60 ? `${args.focus.slice(0, 57)}...` : args.focus;
		line += theme.fg("dim", ` — ${preview}`);
	}
	text.setText(line);
	return text;
}

export function renderAdvisorResult(
	result: AgentToolResult<AdvisorToolDetails>,
	options: ToolRenderResultOptions,
	theme: Theme,
	context: { keyHint?: (binding: string, description: string) => string },
): Container | Text {
	const details = result.details;
	const { expanded, isPartial } = options;

	if (isPartial || details?.status === "pending") {
		const elapsed = details?.elapsedMs ?? 0;
		const timeoutMs = details?.timeoutMs ?? 300000;
		return new Text(theme.fg("muted", `⏳ ${waitingText(elapsed, timeoutMs)}`), 0, 0);
	}

	const status = details?.status && details.status !== "pending" ? details.status : "ok";
	const text = resultText(result.content);
	const elapsed = formatElapsed(details?.elapsedMs ?? 0);

	if (status === "ok") {
		if (!expanded) {
			let line = `${theme.fg("success", "✓")} ${theme.fg("muted", `顾问已回复 · ${elapsed}`)}`;
			const hint = context.keyHint?.("app.tools.expand", "展开查看建议");
			if (hint) line += theme.fg("dim", ` · ${hint}`);
			return new Text(line, 0, 0);
		}
		const container = new Container();
		container.addChild(new Text(`${theme.fg("success", "✓")} ${theme.fg("muted", `顾问已回复 · ${elapsed}`)}`, 0, 0));
		if (details?.focus) container.addChild(new Text(theme.fg("dim", `关注点：${details.focus}`), 0, 0));
		container.addChild(new Spacer(1));
		container.addChild(new Markdown(text, 0, 0, getMarkdownTheme()));
		return container;
	}

	const display = statusDisplay(status, theme);
	const message = text || details?.errorMessage || display.label;
	let line = `${display.icon} ${theme.fg("muted", `${display.label} · ${elapsed}`)}`;
	if (expanded || message) {
		line += `\n${theme.fg(status === "unavailable" ? "error" : "dim", message)}`;
	}
	return new Text(line, 0, 0);
}

export const renderReviewMessage: MessageRenderer<AdvisorReviewDetails> = (message, options, theme) => {
	const details = message.details;
	const status = details?.status ?? "ok";
	const modelName = details?.modelName ?? "顾问";
	const elapsed = formatElapsed(details?.elapsedMs ?? 0);
	const text = resultText(message.content);
	const display = statusDisplay(status === "ok" && details?.verdict === "issues" ? "ok" : status, theme);
	const icon = status === "ok" && details?.verdict === "issues" ? theme.fg("warning", "⚠") : display.icon;
	const label = status === "ok" && details?.verdict === "issues" ? "顾问指出问题" : display.label;
	const header = `${icon} ${theme.fg("toolTitle", theme.bold("顾问审阅"))} ${theme.fg("accent", modelName)} ${theme.fg("muted", `· ${elapsed}`)}`;

	const box = new Box(options.outputPad, 1, (t) => theme.bg("customMessageBg", t));
	if (!options.expanded) {
		const hint = options.keyHint("app.tools.expand", "展开");
		box.addChild(new Text(`${header}${hint ? theme.fg("dim", ` · ${hint}`) : ""}`, 0, 0));
		return box;
	}
	box.addChild(new Text(header, 0, 0));
	if (status === "ok") {
		box.addChild(new Spacer(1));
		box.addChild(new Markdown(text, 0, 0, getMarkdownTheme()));
	} else {
		box.addChild(new Text(theme.fg(status === "unavailable" ? "error" : "dim", text || label), 0, 0));
	}
	return box;
};

export const renderReviewEntry: EntryRenderer<AdvisorEntryData> = (entry, options, theme) => {
	const data = entry.data;
	if (!data) return new Text(theme.fg("muted", "顾问审阅"), 0, 0);

	const status = data.status;
	const elapsed = formatElapsed(data.elapsedMs ?? 0);
	const display = statusDisplay(status, theme);
	const isOkReview = status === "ok" && data.verdict !== "issues";
	const icon = isOkReview ? theme.fg("success", "✓") : display.icon;
	const title = isOkReview ? "顾问复核" : status === "ok" ? "顾问指出问题" : display.label;
	const header = `${icon} ${theme.fg("toolTitle", theme.bold(title))} ${theme.fg("accent", data.modelName)} ${theme.fg("muted", `· ${elapsed}`)}`;

	const box = new Box(1, 1, (t) => theme.bg("customMessageBg", t));
	if (!options.expanded) {
		const hint = options.keyHint("app.tools.expand", "展开");
		box.addChild(new Text(`${header}${hint ? theme.fg("dim", ` · ${hint}`) : ""}`, 0, 0));
		return box;
	}
	box.addChild(new Text(header, 0, 0));
	const text = data.text ?? "";
	if (text) {
		box.addChild(new Spacer(1));
		if (status === "ok") {
			box.addChild(new Markdown(text, 0, 0, getMarkdownTheme()));
		} else {
			box.addChild(new Text(theme.fg(status === "unavailable" ? "error" : "dim", text), 0, 0));
		}
	}
	return box;
};
