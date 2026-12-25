import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";
import type { ThinkingLevel } from "@earendil-works/pi-ai";

export type AdvisorMode = "tool" | "steps" | "time";

export interface AdvisorConfig {
	enabled: boolean;
	model: string;
	reasoning: ThinkingLevel;
	mode: AdvisorMode;
	reviewEverySteps: number;
	reviewIntervalMs: number;
	timeoutMs: number;
	maxReviewsPerTurn: number;
}

export interface AdvisorSessionState {
	enabled?: boolean;
	model?: string;
	reasoning?: ThinkingLevel;
}

export const DEFAULT_CONFIG: AdvisorConfig = {
	enabled: false,
	model: "minimax-cn/MiniMax-M4",
	reasoning: "high",
	mode: "tool",
	reviewEverySteps: 15,
	reviewIntervalMs: 240000,
	timeoutMs: 300000,
	maxReviewsPerTurn: 3,
};

const CONFIG_PATH = path.join(path.dirname(fileURLToPath(import.meta.url)), "config.json");
const THINKING_LEVELS: readonly ThinkingLevel[] = ["minimal", "low", "medium", "high", "xhigh", "max"];

function isPositiveNumber(value: unknown): value is number {
	return typeof value === "number" && Number.isFinite(value) && value > 0;
}

function sanitizeConfig(raw: Record<string, unknown>): AdvisorConfig {
	const config = { ...DEFAULT_CONFIG };
	if (typeof raw.enabled === "boolean") config.enabled = raw.enabled;
	if (typeof raw.model === "string" && raw.model.trim()) config.model = raw.model.trim();
	if (typeof raw.reasoning === "string" && THINKING_LEVELS.includes(raw.reasoning as ThinkingLevel)) {
		config.reasoning = raw.reasoning as ThinkingLevel;
	}
	if (raw.mode === "tool" || raw.mode === "steps" || raw.mode === "time") config.mode = raw.mode;
	if (isPositiveNumber(raw.reviewEverySteps)) config.reviewEverySteps = Math.floor(raw.reviewEverySteps);
	if (isPositiveNumber(raw.reviewIntervalMs)) config.reviewIntervalMs = raw.reviewIntervalMs;
	if (isPositiveNumber(raw.timeoutMs)) config.timeoutMs = raw.timeoutMs;
	if (isPositiveNumber(raw.maxReviewsPerTurn)) config.maxReviewsPerTurn = Math.floor(raw.maxReviewsPerTurn);
	return config;
}

export function loadConfig(): AdvisorConfig {
	try {
		const raw = JSON.parse(fs.readFileSync(CONFIG_PATH, "utf-8")) as unknown;
		if (raw && typeof raw === "object" && !Array.isArray(raw)) {
			return sanitizeConfig(raw as Record<string, unknown>);
		}
	} catch {
		// Missing or unreadable config falls back to defaults.
	}
	return { ...DEFAULT_CONFIG };
}

export function saveConfig(config: AdvisorConfig): void {
	try {
		fs.mkdirSync(path.dirname(CONFIG_PATH), { recursive: true });
		fs.writeFileSync(CONFIG_PATH, `${JSON.stringify(config, null, 2)}\n`, "utf-8");
	} catch {
		// Persisting defaults must never break a session.
	}
}
