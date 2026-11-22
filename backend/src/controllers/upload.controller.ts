import { Request, Response } from "express";
import {
  MusicStorageConfigurationError,
  storeMusicFile,
} from "../services/music-storage.service.js";

export async function uploadMusicFile(
  req: Request,
  res: Response
) {
  try {
    if (!req.file) {
      return res.status(400).json({
        success: false,
        message: "No music file uploaded",
      });
    }

    const storedFile = await storeMusicFile(req.file);

    return res.status(201).json({
      success: true,
      message: "Music file uploaded successfully",
      data: {
        filename: storedFile.filename,
        originalName: req.file.originalname,
        size: req.file.size,
        mimeType: req.file.mimetype,
        url: storedFile.url,
      },
    });
  } catch (error) {
    if (error instanceof MusicStorageConfigurationError) {
      return res.status(503).json({
        success: false,
        message: error.message,
      });
    }

    console.error("Music upload error:", error);

    return res.status(502).json({
      success: false,
      message: "Could not store the music file. Check backend storage logs.",
    });
  }
}