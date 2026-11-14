import 'dotenv/config';
export const env = {
  port: Number(process.env.PORT ?? 4000),
  corsOrigin: process.env.CORS_ORIGIN ?? '*',
  downloadPriceUgx: Number(process.env.DOWNLOAD_PRICE_UGX ?? 700),
  flutterwaveSecretKey: process.env.FLW_SECRET_KEY?.trim() ?? '',
  flutterwaveWebhookSecretHash:
    process.env.FLW_WEBHOOK_SECRET_HASH?.trim() ?? '',
  flutterwaveDefaultCustomerEmail:
    process.env.FLW_DEFAULT_CUSTOMER_EMAIL?.trim() ?? '',
};
