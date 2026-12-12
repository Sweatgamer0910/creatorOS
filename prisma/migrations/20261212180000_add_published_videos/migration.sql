-- CreateTable
CREATE TABLE "published_video" (
    "id" TEXT NOT NULL,
    "youtubeVideoId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "publishedAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "workspaceId" TEXT NOT NULL,
    "contentItemId" TEXT,

    CONSTRAINT "published_video_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "video_capture" (
    "id" TEXT NOT NULL,
    "capturedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "viewCount" INTEGER NOT NULL,
    "likeCount" INTEGER,
    "commentCount" INTEGER,
    "videoId" TEXT NOT NULL,

    CONSTRAINT "video_capture_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "published_video_workspaceId_publishedAt_idx" ON "published_video"("workspaceId", "publishedAt");

-- CreateIndex
CREATE UNIQUE INDEX "published_video_workspaceId_youtubeVideoId_key" ON "published_video"("workspaceId", "youtubeVideoId");

-- CreateIndex
CREATE INDEX "video_capture_videoId_capturedAt_idx" ON "video_capture"("videoId", "capturedAt");

-- CreateIndex
CREATE INDEX "channel_snapshot_channelId_capturedAt_idx" ON "channel_snapshot"("channelId", "capturedAt");

-- AddForeignKey
ALTER TABLE "published_video" ADD CONSTRAINT "published_video_workspaceId_fkey" FOREIGN KEY ("workspaceId") REFERENCES "workspace"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "published_video" ADD CONSTRAINT "published_video_contentItemId_fkey" FOREIGN KEY ("contentItemId") REFERENCES "content_item"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "video_capture" ADD CONSTRAINT "video_capture_videoId_fkey" FOREIGN KEY ("videoId") REFERENCES "published_video"("id") ON DELETE CASCADE ON UPDATE CASCADE;

