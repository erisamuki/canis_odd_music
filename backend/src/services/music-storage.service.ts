import { PutObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { randomUUID } from "crypto";
import { mkdir, writeFile } from "fs/promises";
import path from "path";

import { env } from "../config/env.js";

const neonStorageConfigured = Boolean(
  env.neonStorageEndpoint &&
    env.neonStorageRegion &&
    env.neonStorageAccessKeyId &&
    env.neonStorageSecretAccessKey &&
    env.neonMusicBucket,
);

const neonStorage = neonStorageConfigured
  ? new S3Client({
      region: env.neonStorageRegion,
      endpoint: env.neonStorageEndpoint,
      credentials: {
        accessKeyId: env.neonStorageAccessKeyId,
        secretAccessKey: env.neonStorageSecretAccessKey,
      },
      forcePathStyle: true,
      requestChecksumCalculation: "WHEN_REQUIRED",
    })
  : null;

export class MusicStorageConfigurationError extends Error {
  constructor() {
    super(
      "Neon Object Storage is not configured. Set its endpoint, region, credentials, and music bucket on the backend.",
    );
    this.name = "MusicStorageConfigurationError";
  }
}

export async function storeMusicFile(
  file: Express.Multer.File,
): Promise<{ filename: string; url: string }> {
  const extension = path.extname(file.originalname).toLowerCase();
  const safeName =
    path
      .basename(file.originalname, extension)
      .replace(/[^a-zA-Z0-9-_]/g, "-")
      .toLowerCase() || "track";
  const filename = `${Date.now()}-${safeName}-${randomUUID().slice(0, 8)}${extension}`;
  const contentType =
    extension === ".mp3" ? "audio/mpeg" : "audio/wav";

  if (env.musicStorageDriver === "neon") {
    if (!neonStorage) {
      throw new MusicStorageConfigurationError();
    }

    await neonStorage.send(
      new PutObjectCommand({
        Bucket: env.neonMusicBucket,
        Key: filename,
        Body: file.buffer,
        ContentType: contentType,
        CacheControl: "public, max-age=31536000, immutable",
      }),
    );

    return {
      filename,
      url: [
        env.neonStorageEndpoint.replace(/\/+$/, ""),
        encodeURIComponent(env.neonMusicBucket),
        encodeURIComponent(filename),
      ].join("/"),
    };
  }

  if (env.musicStorageDriver !== "local") {
    throw new Error(
      `Unsupported MUSIC_STORAGE_DRIVER: ${env.musicStorageDriver}`,
    );
  }

  const uploadPath = path.join(
    process.cwd(),
    "uploads",
    "music",
  );
  await mkdir(uploadPath, { recursive: true });
  await writeFile(path.join(uploadPath, filename), file.buffer);

  return {
    filename,
    url: `/uploads/music/${filename}`,
  };
}
