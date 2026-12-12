import type { updateScript } from "@/lib/scripts/actions";

// Script fields /api/v1 lets a client change. updateScript validates their
// values with its own strict schema; this only drops keys the app sends
// back as part of a whole Script (id, updatedAt, createdAt, idea…).
const EDITABLE_SCRIPT_FIELDS = [
  "title",
  "hook",
  "intro",
  "body",
  "outro",
  "hookComplete",
  "introComplete",
  "bodyComplete",
  "outroComplete",
  "ideaId",
] as const;

type ScriptFields = Parameters<typeof updateScript>[1];

export function pickEditableScriptFields(
  raw: Record<string, unknown>,
): ScriptFields {
  const out: Record<string, unknown> = {};
  for (const key of EDITABLE_SCRIPT_FIELDS) {
    if (Object.hasOwn(raw, key)) out[key] = raw[key];
  }
  return out as ScriptFields;
}
