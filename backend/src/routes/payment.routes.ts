import { Router } from "express";

import {
  createMusicPayment,
  createDownloadPayment,
  createDonationPayment,
  getMusicPaymentStatus,
  handleFlutterwaveWebhook,
} from "../controllers/payment.controller.js";

const router = Router();

router.post("/music/:musicId", createMusicPayment);

router.post("/download/:musicId", createDownloadPayment);

router.post("/donation", createDonationPayment);

router.post("/flutterwave/webhook", handleFlutterwaveWebhook);

router.get("/:reference", getMusicPaymentStatus);

export default router;