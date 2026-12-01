/*
  Pi notify extension: sends terminal desktop notifications (OSC 777) and
  Apprise alerts (--tag pi) when Pi finishes a turn or waits for user input.
*/
import { execFile } from "node:child_process";
import { basename } from "node:path";

// Remove control bytes and semicolons so text cannot break an OSC sequence.
function sanitizeOsc(text: string): string {
  return text.replace(/[\x00-\x1f\x7f;]/g, " ");
}

// Send an OSC 777 desktop notification through the terminal (forwarded by Zellij over SSH).
function notifyTerminal(title: string, body: string): void {
  if (!process.stdout.isTTY) return;
  const safeTitle = sanitizeOsc(title);
  const safeBody = sanitizeOsc(body);
  process.stdout.write(`\x1b]777;notify;${safeTitle};${safeBody}\x07`);
}

// Forward the alert to Apprise targets tagged "pi" (no-op if Apprise is absent).
function notifyApprise(title: string, body: string): void {
  execFile("apprise", ["-t", title, "-b", body, "--tag", "pi"], () => {});
}

function notify(title: string, body: string): void {
  notifyTerminal(title, body);
  notifyApprise(title, body);
}

function projectName(ctx: any): string {
  return basename(ctx?.cwd || process.cwd());
}

export default function (pi: any) {
  // Fires once the full run settles (after retries, compaction, and follow-ups).
  pi.on("agent_settled", async (event: any, ctx: any) => {
    if (event?.aborted) return;
    notify(`Pi (${projectName(ctx)})`, "Ready for input");
  });

  // Fires when an extension opens a blocking user prompt.
  pi.on("ui_prompt_start", async (event: any, ctx: any) => {
    const detail = event?.title ? `Needs input: ${event.title}` : "Needs your input";
    notify(`Pi (${projectName(ctx)})`, detail);
  });
}
