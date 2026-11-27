import { env } from "../config/env.js";

const apiUrl = "https://api.flutterwave.com/v3";

type JsonRecord = Record<string, unknown>;

export class FlutterwaveConfigurationError extends Error {
  constructor() {
    super("Flutterwave is not configured");
    this.name = "FlutterwaveConfigurationError";
  }
}

export class FlutterwaveRequestError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "FlutterwaveRequestError";
  }
}

function isRecord(value: unknown): value is JsonRecord {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

async function flutterwaveRequest(
  path: string,
  init: RequestInit,
): Promise<JsonRecord> {
  if (!env.flutterwaveSecretKey) {
    throw new FlutterwaveConfigurationError();
  }

  const response = await fetch(`${apiUrl}${path}`, {
    ...init,
    signal: AbortSignal.timeout(15000),
    headers: {
      Authorization: `Bearer ${env.flutterwaveSecretKey}`,
      "Content-Type": "application/json",
      ...init.headers,
    },
  });
  const body: unknown = await response.json();

  if (!response.ok || !isRecord(body) || body.status !== "success") {
    const message =
      isRecord(body) && typeof body.message === "string"
        ? body.message
        : "Flutterwave request failed";
    throw new FlutterwaveRequestError(message);
  }

  return body;
}

export async function createUgandaMobileMoneyCharge(input: {
  txRef: string;
  amount: number;
  email: string;
  phoneNumber: string;
  network: "MTN" | "AIRTEL";
}): Promise<{ redirectUrl: string; transactionId: number | null }> {
  const body = await flutterwaveRequest(
    "/charges?type=mobile_money_uganda",
    {
      method: "POST",
      body: JSON.stringify({
        tx_ref: input.txRef,
        amount: input.amount,
        currency: "UGX",
        email: input.email,
        phone_number: input.phoneNumber,
        network: input.network,
      }),
    },
  );
  const meta = body.meta;
  const authorization = isRecord(meta) ? meta.authorization : null;
  const redirect = isRecord(authorization) ? authorization.redirect : null;

  if (typeof redirect !== "string") {
    throw new Error("Flutterwave did not return a payment redirect");
  }

  const redirectUrl = new URL(redirect);
  if (redirectUrl.protocol !== "https:") {
    throw new Error("Flutterwave returned an invalid payment redirect");
  }

  const data = body.data;
  const parsedTransactionId = isRecord(data) ? Number(data.id) : Number.NaN;
  const transactionId = Number.isSafeInteger(parsedTransactionId) &&
      parsedTransactionId > 0
    ? parsedTransactionId
    : null;

  return { redirectUrl: redirectUrl.toString(), transactionId };
}

export async function verifyFlutterwaveTransaction(
  transactionId: number,
): Promise<{
  id: number;
  txRef: string;
  status: string;
  amount: number;
  currency: string;
}> {
  const body = await flutterwaveRequest(
    `/transactions/${transactionId}/verify`,
    { method: "GET" },
  );
  const data = body.data;

  if (
    !isRecord(data) ||
    typeof data.tx_ref !== "string" ||
    typeof data.status !== "string" ||
    typeof data.currency !== "string"
  ) {
    throw new Error("Flutterwave returned an invalid verification response");
  }

  const id = Number(data.id);
  const amount = Number(data.amount);
  if (!Number.isSafeInteger(id) || !Number.isFinite(amount)) {
    throw new Error("Flutterwave returned invalid transaction details");
  }

  return {
    id,
    txRef: data.tx_ref,
    status: data.status,
    amount,
    currency: data.currency,
  };
}
