-- CreateTable
CREATE TABLE "video_room" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "stage" TEXT NOT NULL DEFAULT 'idea',
    "brief" TEXT NOT NULL DEFAULT '',
    "titleOptions" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "shotList" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "thumbnailBrief" TEXT NOT NULL DEFAULT '',
    "researchNotes" JSONB NOT NULL DEFAULT '[]',
    "filmingChecklist" JSONB NOT NULL DEFAULT '[]',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "workspaceId" TEXT NOT NULL,
    "ideaId" TEXT,
    "scriptId" TEXT,
    "contentItemId" TEXT,

    CONSTRAINT "video_room_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "contribution" (
    "id" TEXT NOT NULL,
    "author" TEXT NOT NULL,
    "kind" TEXT NOT NULL,
    "confidence" TEXT NOT NULL,
    "evidence" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "body" TEXT NOT NULL,
    "target" TEXT NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'proposed',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "roomId" TEXT NOT NULL,

    CONSTRAINT "contribution_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "handoff" (
    "id" TEXT NOT NULL,
    "from" TEXT NOT NULL,
    "to" TEXT NOT NULL,
    "target" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "roomId" TEXT NOT NULL,

    CONSTRAINT "handoff_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "channel_memory_entry" (
    "id" TEXT NOT NULL,
    "category" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "source" TEXT NOT NULL DEFAULT 'you',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "workspaceId" TEXT NOT NULL,

    CONSTRAINT "channel_memory_entry_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "video_room_workspaceId_updatedAt_idx" ON "video_room"("workspaceId", "updatedAt");

-- CreateIndex
CREATE INDEX "contribution_roomId_createdAt_idx" ON "contribution"("roomId", "createdAt");

-- CreateIndex
CREATE INDEX "handoff_roomId_createdAt_idx" ON "handoff"("roomId", "createdAt");

-- CreateIndex
CREATE INDEX "channel_memory_entry_workspaceId_createdAt_idx" ON "channel_memory_entry"("workspaceId", "createdAt");

-- AddForeignKey
ALTER TABLE "video_room" ADD CONSTRAINT "video_room_workspaceId_fkey" FOREIGN KEY ("workspaceId") REFERENCES "workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "video_room" ADD CONSTRAINT "video_room_ideaId_fkey" FOREIGN KEY ("ideaId") REFERENCES "idea"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "video_room" ADD CONSTRAINT "video_room_scriptId_fkey" FOREIGN KEY ("scriptId") REFERENCES "script"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "video_room" ADD CONSTRAINT "video_room_contentItemId_fkey" FOREIGN KEY ("contentItemId") REFERENCES "content_item"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "contribution" ADD CONSTRAINT "contribution_roomId_fkey" FOREIGN KEY ("roomId") REFERENCES "video_room"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "handoff" ADD CONSTRAINT "handoff_roomId_fkey" FOREIGN KEY ("roomId") REFERENCES "video_room"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "channel_memory_entry" ADD CONSTRAINT "channel_memory_entry_workspaceId_fkey" FOREIGN KEY ("workspaceId") REFERENCES "workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE;

