/*
  Pi notify extension: forwards turn-complete, error, and input-needed alerts
  to Apprise (--tag pi) with session, task, reply, and Zellij context.
  Off by default; toggle per session with `/notify` (or `--notify` CLI flag).
*/
import { execFile } from "node:child_process";
import { homedir, hostname } from "node:os";
import { basename } from "node:path";

interface ZellijPane {
  id: number;
  is_plugin?: boolean;
  title?: string;
  tab_name?: string;
  tab_position?: number;
}

const MAX_SNIPPET = 180;
const CUSTOM_TYPE = "mm-notify-state";
const STATUS_KEY = "mm-notify";

function formatCwd(cwd: string): string {
  const home = homedir();
  if (cwd === home) return "~";
  if (cwd.startsWith(`${home}/`)) return `~/${cwd.slice(home.length + 1)}`;
  return cwd;
}

function summarizeText(raw: string, maxLen = MAX_SNIPPET): string {
  const collapsed = raw.replace(/\s+/g, " ").trim();
  if (collapsed.length <= maxLen) return collapsed;
  return `${collapsed.slice(0, maxLen - 1)}…`;
}

function extractText(content: unknown): string {
  if (typeof content === "string") return content;
  if (!Array.isArray(content)) return "";
  return content
    .filter((block: any) => block?.type === "text" && typeof block.text === "string")
    .map((block: any) => block.text)
    .join(" ");
}

// Read the latest user task and assistant outcome from the active session branch.
function getLatestTurnContext(ctx: any): {
  task?: string;
  reply?: string;
  error?: string;
} {
  const branch = ctx?.sessionManager?.getBranch?.();
  if (!Array.isArray(branch)) return {};

  let task: string | undefined;
  let reply: string | undefined;
  let error: string | undefined;

  for (let i = branch.length - 1; i >= 0; i--) {
    const entry = branch[i];
    if (entry?.type !== "message" || !entry.message) continue;
    const msg = entry.message;

    if (!reply && !error && msg.role === "assistant") {
      if (msg.stopReason === "error" && msg.errorMessage) {
        error = summarizeText(msg.errorMessage);
      } else {
        const text = extractText(msg.content);
        if (text.trim()) reply = summarizeText(text);
      }
    } else if (!task && msg.role === "user") {
      const text = extractText(msg.content);
      if (text.trim()) task = summarizeText(text, 120);
    }

    if (task && (reply || error)) break;
  }

  return { task, reply, error };
}

// Look up the current Zellij tab and pane title for ZELLIJ_PANE_ID, if running in Zellij.
function getZellijLocation(): Promise<string | undefined> {
  const session = process.env.ZELLIJ_SESSION_NAME;
  if (!session) return Promise.resolve(undefined);

  const paneId = Number(process.env.ZELLIJ_PANE_ID);
  if (!Number.isFinite(paneId)) return Promise.resolve(session);

  return new Promise((resolve) => {
    execFile("zellij", ["action", "list-panes", "--all", "--json"], { timeout: 1500 }, (err, stdout) => {
      if (err) {
        resolve(`${session} (pane ${paneId})`);
        return;
      }
      try {
        const panes = JSON.parse(stdout) as ZellijPane[];
        const pane = panes.find((p) => !p.is_plugin && p.id === paneId);
        if (!pane) {
          resolve(`${session} (pane ${paneId})`);
          return;
        }
        const parts = [session];
        if (pane.tab_name) parts.push(pane.tab_name);
        if (pane.title) parts.push(pane.title);
        resolve(parts.join(" / "));
      } catch {
        resolve(`${session} (pane ${paneId})`);
      }
    });
  });
}

// Read persisted on/off state from the active session, defaulting to false.
function readSessionEnabled(ctx: any, fallback: boolean): boolean {
  const entries = ctx?.sessionManager?.getEntries?.();
  if (!Array.isArray(entries)) return fallback;
  for (let i = entries.length - 1; i >= 0; i--) {
    const entry = entries[i];
    if (entry?.type === "custom" && entry.customType === CUSTOM_TYPE && typeof entry.data?.enabled === "boolean") {
      return entry.data.enabled;
    }
  }
  return fallback;
}

// Forward the alert to Apprise targets tagged "pi" (no-op if Apprise is absent).
async function notifyApprise(pi: any, ctx: any, statusLine: string, detailLine?: string): Promise<void> {
  const cwd = ctx?.cwd || process.cwd();
  const project = basename(cwd);
  const sessionName = pi.getSessionName?.() || ctx?.sessionManager?.getSessionName?.();
  const sessionId = ctx?.sessionManager?.getSessionId?.()?.slice(0, 8);
  const zellijLoc = await getZellijLocation();

  const label = sessionName || project;
  const title = `Pi: ${label}`;

  const lines = [statusLine];
  if (detailLine) lines.push(detailLine);
  if (zellijLoc) lines.push(`Zellij: ${zellijLoc}`);
  if (sessionName && sessionId) {
    lines.push(`Session: ${sessionName} (${sessionId})`);
  } else if (sessionId) {
    lines.push(`Session: ${sessionId}`);
  }
  lines.push(`Dir: ${formatCwd(cwd)}`);
  lines.push(`Host: ${hostname()}`);

  execFile("apprise", ["-t", title, "-b", lines.join("\n"), "--tag", "pi"], () => {});
}

export default function (pi: any) {
  let enabled = false;

  pi.registerFlag("notify", {
    description: "Enable Apprise notifications for this session",
    type: "boolean",
    default: false,
  });

  function updateFooter(ctx: any): void {
    ctx?.ui?.setStatus?.(STATUS_KEY, enabled ? "notify:on" : undefined);
  }

  pi.on("session_start", async (_event: any, ctx: any) => {
    const flagOn = pi.getFlag?.("notify") === true;
    enabled = readSessionEnabled(ctx, flagOn);
    updateFooter(ctx);
  });

  pi.registerCommand("notify", {
    description: "Toggle Apprise notifications for this session (/notify [on|off|status])",
    handler: async (args: string, ctx: any) => {
      const arg = (args || "").trim().toLowerCase();
      if (arg === "status") {
        ctx.ui?.notify?.(`Apprise notifications are ${enabled ? "ON" : "OFF"}`, "info");
        return;
      }
      if (arg === "on") {
        enabled = true;
      } else if (arg === "off") {
        enabled = false;
      } else if (arg === "") {
        enabled = !enabled;
      } else {
        ctx.ui?.notify?.("Usage: /notify [on|off|status]", "warning");
        return;
      }
      pi.appendEntry(CUSTOM_TYPE, { enabled });
      updateFooter(ctx);
      ctx.ui?.notify?.(`Apprise notifications ${enabled ? "enabled" : "disabled"} for this session`, "info");
    },
  });

  // Fires once the full run settles (after retries, compaction, and follow-ups).
  pi.on("agent_settled", async (event: any, ctx: any) => {
    if (!enabled || event?.aborted) return;
    const { task, reply, error } = getLatestTurnContext(ctx);
    if (error) {
      await notifyApprise(pi, ctx, task ? `Failed: ${task}` : "Run failed", `Error: ${error}`);
      return;
    }
    const status = task ? `Done: ${task}` : "Done (ready for input)";
    await notifyApprise(pi, ctx, status, reply ? `Summary: ${reply}` : undefined);
  });

  // Fires when an extension opens a blocking user prompt.
  pi.on("ui_prompt_start", async (event: any, ctx: any) => {
    if (!enabled) return;
    const kind = event?.kind ? ` (${event.kind})` : "";
    const prompt = event?.title ? summarizeText(event.title) : "Waiting for user input";
    const { task } = getLatestTurnContext(ctx);
    await notifyApprise(pi, ctx, `Needs input${kind}: ${prompt}`, task ? `Task: ${task}` : undefined);
  });
}
