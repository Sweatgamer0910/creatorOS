import { prisma } from "@/lib/prisma";

// Ownership checks for ids that arrive from the client and get written as
// links (an idea's series, a script's idea, a pipeline card's idea/script).
//
// Server actions are reachable by direct POST with any arguments, so a
// workspace-scoped `where` on the record being written isn't enough: the
// *linked* ids must belong to the same workspace too. Without this, a user
// could link their pipeline card to someone else's idea id and then read
// that idea's title back through the card's `include`.

export type LinkedIds = {
  ideaId?: string | null;
  scriptId?: string | null;
  seriesId?: string | null;
  contentItemId?: string | null;
};

export class ForeignLinkError extends Error {
  constructor(field: keyof LinkedIds) {
    super(`Not found: ${field}`);
    this.name = "ForeignLinkError";
  }
}

/**
 * Throws unless every non-empty id in `links` belongs to `workspaceId`.
 * Null/undefined ids are allowed (they clear or skip the link).
 */
export async function assertLinksInWorkspace(
  workspaceId: string,
  links: LinkedIds,
): Promise<void> {
  const checks: Promise<void>[] = [];

  if (links.ideaId) {
    const id = links.ideaId;
    checks.push(
      prisma.idea.count({ where: { id, workspaceId } }).then((n) => {
        if (n === 0) throw new ForeignLinkError("ideaId");
      }),
    );
  }
  if (links.scriptId) {
    const id = links.scriptId;
    checks.push(
      prisma.script.count({ where: { id, workspaceId } }).then((n) => {
        if (n === 0) throw new ForeignLinkError("scriptId");
      }),
    );
  }
  if (links.seriesId) {
    const id = links.seriesId;
    checks.push(
      prisma.series.count({ where: { id, workspaceId } }).then((n) => {
        if (n === 0) throw new ForeignLinkError("seriesId");
      }),
    );
  }

  if (links.contentItemId) {
    const id = links.contentItemId;
    checks.push(
      prisma.contentItem.count({ where: { id, workspaceId } }).then((n) => {
        if (n === 0) throw new ForeignLinkError("contentItemId");
      }),
    );
  }

  await Promise.all(checks);
}
