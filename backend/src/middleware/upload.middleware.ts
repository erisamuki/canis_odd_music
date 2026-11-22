import multer from "multer";
import path from "path";

const fileFilter: multer.Options["fileFilter"] = (
  _req,
  file,
  cb
) => {
  const allowedMimeTypes = [
    "audio/mpeg",
    "audio/mp3",
    "audio/wav",
    "audio/x-wav",
    "application/octet-stream",
  ];

  const allowedExtensions = [".mp3", ".wav"];

  const extension = path
    .extname(file.originalname)
    .toLowerCase();

  if (
    allowedMimeTypes.includes(file.mimetype) &&
    allowedExtensions.includes(extension)
  ) {
    cb(null, true);
    return;
  }

  cb(
    new Error(
      "Only MP3 and WAV audio files are allowed"
    )
  );
};

export const uploadMusic = multer({
  storage: multer.memoryStorage(),
  fileFilter,
  limits: {
    fileSize: 50 * 1024 * 1024,
  },
});