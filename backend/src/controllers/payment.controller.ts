import { Request, Response } from "express";
import { randomBytes, timingSafeEqual } from "crypto";
import prisma from "../config/prisma.js";
import { env } from "../config/env.js";
import {
  createUgandaMobileMoneyCharge,
  FlutterwaveConfigurationError,
  FlutterwaveRequestError,
  verifyFlutterwaveTransaction,
} from "../services/flutterwave.service.js";

const DOWNLOAD_PRICE = 700;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function normalizeUgandaMobileNumber(value: unknown): string | null {
  const digits = String(value ?? "").replace(/\D/g, "");
  const nationalNumber = digits.startsWith("256")
    ? digits.slice(3)
    : digits.startsWith("0")
      ? digits.slice(1)
      : digits;

  return /^7\d{8}$/.test(nationalNumber)
    ? `256${nationalNumber}`
    : null;
}

export async function createMusicPayment(
  req: Request,
  res: Response
) {
  try {
    const musicId = Number(req.params.musicId);
    const body = isRecord(req.body) ? req.body : {};

    if (!Number.isInteger(musicId)) {
      return res.status(400).json({
        success: false,
        message: "Invalid music ID",
      });
    }

    const music = await prisma.music.findUnique({
      where: { id: musicId },
    });

    if (!music) {
      return res.status(404).json({
        success: false,
        message: "Music not found",
      });
    }

    const network = body.network;
    if (network !== "MTN" && network !== "AIRTEL") {
      return res.status(400).json({
        success: false,
        message: "Select MTN or Airtel Mobile Money",
      });
    }

    const phone = normalizeUgandaMobileNumber(body.phone);
    if (!phone) {
      return res.status(400).json({
        success: false,
        message: "Enter a valid Uganda mobile-money number",
      });
    }

    const providerEmail = env.flutterwaveDefaultCustomerEmail
      .trim()
      .toLowerCase();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(providerEmail)) {
      return res.status(503).json({
        success: false,
        message: "Configure FLW_DEFAULT_CUSTOMER_EMAIL in the backend",
      });
    }

    if (!env.flutterwaveSecretKey) {
      return res.status(503).json({
        success: false,
        message: "Flutterwave payment is not configured",
      });
    }

    const amount = music.price || DOWNLOAD_PRICE;
    if (!Number.isInteger(amount) || amount <= 0) {
      return res.status(400).json({
        success: false,
        message: "This track does not have a valid download price",
      });
    }

    const reference = `MUSIC-${randomBytes(24).toString("hex")}`;
    const payment = await prisma.payment.create({
      data: {
        reference,
        amount,
        method: "MOBILE_MONEY",
        phone,
        email: null,
        musicId: music.id,
      },
    });

    let charge: Awaited<ReturnType<typeof createUgandaMobileMoneyCharge>>;
    try {
      charge = await createUgandaMobileMoneyCharge({
        txRef: reference,
        amount,
        email: providerEmail,
        phoneNumber: phone,
        network,
      });
    } catch (error) {
      if (error instanceof FlutterwaveConfigurationError) {
        return res.status(503).json({
          success: false,
          message: "Flutterwave payment is not configured",
        });
      }

      if (error instanceof FlutterwaveRequestError) {
        await prisma.payment.updateMany({
          where: { id: payment.id, status: "PENDING" },
          data: { status: "FAILED" },
        });
      }

      console.error("Flutterwave charge creation error:", error);
      return res.status(502).json({
        success: false,
        message:
          error instanceof FlutterwaveRequestError
            ? "Flutterwave rejected the payment request. You can try again."
            : "We could not confirm whether payment started. If you received a prompt, do not retry yet.",
      });
    }

    if (charge.transactionId !== null) {
      await prisma.payment.update({
        where: { id: payment.id },
        data: { flutterwaveTransactionId: charge.transactionId },
      });
    }

    return res.status(201).json({
      success: true,
      reference: payment.reference,
      amount: payment.amount,
      status: payment.status,
      redirectUrl: charge.redirectUrl,
      message: "Approve the payment prompt on your phone to continue.",
    });
  } catch (error) {
    console.error("Create music payment error:", error);

    return res.status(500).json({
      success: false,
      message: "Failed to create payment",
    });
  }
}

export const createDownloadPayment = createMusicPayment;

export async function getMusicPaymentStatus(
  req: Request,
  res: Response
) {
  try {
    const reference = Array.isArray(req.params.reference)
      ? req.params.reference[0]
      : req.params.reference;

    if (!reference) {
      return res.status(400).json({
        success: false,
        message: "Payment reference is required",
      });
    }

    let payment = await prisma.payment.findUnique({
      where: { reference },
      include: { downloads: { select: { downloadKey: true } } },
    });

    if (!payment || !payment.musicId) {
      return res.status(404).json({
        success: false,
        message: "Music payment not found",
      });
    }

    if (
      payment.status === "PENDING" &&
      payment.flutterwaveTransactionId !== null
    ) {
      await verifyAndCompletePayment(
        payment,
        payment.flutterwaveTransactionId,
      );
      payment = await prisma.payment.findUnique({
        where: { reference },
        include: { downloads: { select: { downloadKey: true } } },
      });
      if (!payment) {
        return res.status(404).json({
          success: false,
          message: "Music payment not found",
        });
      }
    }

    return res.json({
      success: true,
      data: {
        status: payment.status,
        downloadKey: payment.downloads[0]?.downloadKey ?? null,
      },
    });
  } catch (error) {
    console.error("Get music payment status error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to get payment status",
    });
  }
}

export async function createDonationPayment(
  req: Request,
  res: Response
) {
  try {
    const amount = Number(req.body.amount);

    if (!Number.isInteger(amount) || amount <= 0) {
      return res.status(400).json({
        success: false,
        message: "A valid donation amount is required",
      });
    }

    const payment = await prisma.payment.create({
      data: {
        reference: `DONATION-${Date.now()}`,
        amount,
        method:
          req.body.method === "CARD"
            ? "CARD"
            : "MOBILE_MONEY",
        phone: req.body.phone || null,
        email: req.body.email || null,
      },
    });

    await prisma.donation.create({
      data: {
        amount,
        name: req.body.name || null,
        email: req.body.email || null,
        message: req.body.message || null,
        paymentId: payment.id,
      },
    });

    return res.status(201).json({
      success: true,
      reference: payment.reference,
      amount: payment.amount,
      status: payment.status,
      message: "Donation payment request created.",
    });
  } catch (error) {
    console.error("Create donation payment error:", error);

    return res.status(500).json({
      success: false,
      message: "Failed to create donation payment",
    });
  }
}

export async function handleFlutterwaveWebhook(
  req: Request,
  res: Response
) {
  try {
    const webhookSecret = env.flutterwaveWebhookSecretHash;
    if (!webhookSecret) {
      return res.status(503).send("Flutterwave webhook is not configured");
    }

    const receivedHash = req.get("verif-hash") ?? "";
    const expectedHashBuffer = Buffer.from(webhookSecret);
    const receivedHashBuffer = Buffer.from(receivedHash);
    if (
      expectedHashBuffer.length !== receivedHashBuffer.length ||
      !timingSafeEqual(expectedHashBuffer, receivedHashBuffer)
    ) {
      return res.status(401).send("Invalid webhook signature");
    }

    const payload: unknown = req.body;
    if (!isRecord(payload) || payload.event !== "charge.completed") {
      return res.sendStatus(200);
    }

    const data = payload.data;
    if (!isRecord(data)) {
      return res.status(400).send("Invalid charge event");
    }

    const transactionId = Number(data.id);
    const reference = typeof data.tx_ref === "string" ? data.tx_ref : "";
    if (!Number.isSafeInteger(transactionId) || transactionId <= 0 || !reference) {
      return res.status(400).send("Invalid charge details");
    }

    const payment = await prisma.payment.findUnique({
      where: { reference },
    });
    if (!payment || !payment.musicId || payment.status === "COMPLETED") {
      return res.sendStatus(200);
    }

    await verifyAndCompletePayment(payment, transactionId);

    return res.sendStatus(200);
  } catch (error) {
    console.error("Flutterwave webhook error:", error);

    return res.status(500).send("Failed to process payment notification");
  }
}

async function verifyAndCompletePayment(
  payment: {
    id: number;
    amount: number;
    reference: string | null;
    musicId: number | null;
  },
  transactionId: number,
): Promise<void> {
  const transaction = await verifyFlutterwaveTransaction(transactionId);
  if (
    transaction.id !== transactionId ||
    transaction.txRef !== payment.reference ||
    transaction.currency !== "UGX" ||
    transaction.amount < payment.amount
  ) {
    console.error(
      "Flutterwave transaction did not match payment:",
      payment.reference,
    );
    return;
  }

  if (transaction.status === "failed") {
    await prisma.payment.updateMany({
      where: { id: payment.id, status: "PENDING" },
      data: { status: "FAILED" },
    });
    return;
  }

  if (transaction.status !== "successful" || payment.musicId === null) {
    return;
  }

  const musicId = payment.musicId;
  await prisma.$transaction(async (transactionClient) => {
    const updated = await transactionClient.payment.updateMany({
      where: { id: payment.id, status: "PENDING" },
      data: { status: "COMPLETED" },
    });

    if (updated.count === 0) {
      return;
    }

    await transactionClient.download.create({
      data: {
        musicId,
        paymentId: payment.id,
        downloadKey: randomBytes(32).toString("hex"),
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
      },
    });
  });
}