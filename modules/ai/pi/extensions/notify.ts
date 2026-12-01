/*
  Pi notify extension: forwards turn-complete and input-needed alerts to
  Apprise (--tag pi). Terminal/desktop alerts are handled natively via OSC 7501.
*/
import { execFile } from "node:child_process";
import { basename } from "node:path";

// Forward the alert to Apprise targets tagged "pi" (no-op if Apprise is absent).
function notifyApprise(title: string, body: string): void {
  execFile("apprise", ["-t", title, "-b", body, "--tag", "pi"], () => {});
}

function projectName(ctx: any): string {
  return basename(ctx?.cwd || process.cwd());
}

export default function (pi: any) {
  // Fires once the full run settles (after retries, compaction, and follow-ups).
  pi.on("agent_settled", async (event: any, ctx: any) => {
    if (event?.aborted) return;
    notifyApprise(`Pi (${projectName(ctx)})`, "Ready for input");
  });

  // Fires when an extension opens a blocking user prompt.
  pi.on("ui_prompt_start", async (event: any, ctx: any) => {
    const detail = event?.title ? `Needs input: ${event.title}` : "Needs your input";
    notifyApprise(`Pi (${projectName(ctx)})`, detail);
  });
}
