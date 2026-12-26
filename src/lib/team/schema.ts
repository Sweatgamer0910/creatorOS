import { z } from "zod";
import { PIPELINE_STAGES } from "@/lib/pipeline/stages";

// Input shapes for the team routes under /api/v1 (Video Rooms,
// contributions, handoffs, Channel Memory). They mirror the iOS app's
// Models.swift on the ios-shell branch: change both sides together, and keep
// src/app/api/v1/team.contract.test.ts passing.
//
// zod objects strip unknown keys, so the app can send back a whole record
// (id, createdAt, updatedAt…) and only the editable fields are used.

const stages = PIPELINE_STAGES.map((s) => s.status) as [string, ...string[]];

export const TEAMMATES = [
  "writer",
  "researcher",
  "packager",
  "director",
  "producer",
  "analyst",
] as const;
export const KINDS = [
  "fact",
  "pattern",
  "recommendation",
  "hypothesis",
] as const;
export const CONFIDENCES = ["high", "medium", "exploratory"] as const;
export const STATUSES = [
  "proposed",
  "accepted",
  "edited",
  "dismissed",
] as const;
export const MEMORY_CATEGORIES = [
  "voice",
  "audience",
  "format",
  "lesson",
  "avoid",
] as const;

const SCRIPT_SECTIONS = ["hook", "intro", "body", "outro"] as const;
const PLAIN_TARGETS = [
  "brief",
  "researchNotes",
  "titleOptions",
  "thumbnail",
  "shotList",
  "takes", // a Take Check summary; accepting it changes nothing in the room
] as const;
export const TARGETS = [
  ...PLAIN_TARGETS,
  ...SCRIPT_SECTIONS.map((s) => `script.${s}` as const),
] as const;

const text = (max: number) => z.string().max(max);
const title = z.string().trim().min(1).max(300);
const id = z.string().min(1).max(100);

const researchNote = z.object({
  id,
  text: text(20_000),
  link: z.url().max(2_000).nullish(),
  addedAt: z.iso.datetime({ offset: true }),
});

const checklistItem = z.object({
  id,
  text: text(500),
  isDone: z.boolean(),
});

const links = {
  ideaId: id.nullish(),
  scriptId: id.nullish(),
  contentItemId: id.nullish(),
};

export const newRoomSchema = z.object({
  title,
  stage: z.enum(stages).default("idea"),
  ...links,
  brief: text(20_000).default(""),
  researchNotes: z.array(researchNote).max(200).default([]),
});

// PUT-style: the app always sends the whole room. Missing optional fields
// mean "empty", matching how VideoRoom decodes them.
export const updateRoomSchema = z.object({
  title,
  stage: z.enum(stages),
  ...links,
  brief: text(20_000).default(""),
  titleOptions: z.array(text(300)).max(50).default([]),
  shotList: z.array(text(1_000)).max(200).default([]),
  thumbnailBrief: text(5_000).default(""),
  researchNotes: z.array(researchNote).max(200).default([]),
  filmingChecklist: z.array(checklistItem).max(200).default([]),
});

export const newContributionSchema = z.object({
  author: z.enum(TEAMMATES),
  kind: z.enum(KINDS),
  confidence: z.enum(CONFIDENCES),
  evidence: z.array(text(1_000)).max(50).default([]),
  body: z.string().trim().min(1).max(20_000),
  target: z.enum(TARGETS),
});

// Only the creator's decision and wording change. Who said it, the labels
// and the evidence stay as proposed (same rule as MockCreatorAPI).
export const updateContributionSchema = z.object({
  body: z.string().trim().min(1).max(20_000),
  status: z.enum(STATUSES),
});

export const newHandoffSchema = z.object({
  from: z.enum(TEAMMATES),
  to: z.enum(TEAMMATES),
  target: z.enum(TARGETS),
});

const memorySource = z.enum(["you", ...TEAMMATES]);

export const newMemorySchema = z.object({
  category: z.enum(MEMORY_CATEGORIES),
  text: z.string().trim().min(1).max(5_000),
  source: memorySource.default("you"),
});

export const updateMemorySchema = z.object({
  category: z.enum(MEMORY_CATEGORIES),
  text: z.string().trim().min(1).max(5_000),
});

export type NewRoom = z.infer<typeof newRoomSchema>;
export type UpdateRoom = z.infer<typeof updateRoomSchema>;
export type NewContribution = z.infer<typeof newContributionSchema>;
export type UpdateContribution = z.infer<typeof updateContributionSchema>;
export type NewHandoff = z.infer<typeof newHandoffSchema>;
export type NewMemory = z.infer<typeof newMemorySchema>;
export type UpdateMemory = z.infer<typeof updateMemorySchema>;

/**
 * The label a claim may carry given its evidence. Without evidence, a Fact
 * becomes a Hypothesis and any confidence is capped at Exploratory. Same
 * rule as Contribution.honestLabel in Models.swift, applied again here so
 * no client can store an unsupported "fact".
 */
export function honestLabel(
  kind: (typeof KINDS)[number],
  confidence: (typeof CONFIDENCES)[number],
  evidence: string[],
) {
  const cleaned = evidence.map((e) => e.trim()).filter((e) => e.length > 0);
  if (cleaned.length > 0) return { kind, confidence, evidence: cleaned };
  return {
    kind: kind === "fact" ? ("hypothesis" as const) : kind,
    confidence: "exploratory" as const,
    evidence: cleaned,
  };
}
