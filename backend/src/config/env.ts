import 'dotenv/config';
export const env = {
  port: Number(process.env.PORT ?? 4000),
  corsOrigin: process.env.CORS_ORIGIN ?? '*',
  musicStorageDriver:
    process.env.MUSIC_STORAGE_DRIVER?.trim().toLowerCase() ??
    (process.env.NODE_ENV === 'production' ? 'neon' : 'local'),
  neonStorageEndpoint: process.env.AWS_ENDPOINT_URL_S3?.trim() ?? '',
  neonStorageRegion: process.env.AWS_REGION?.trim() ?? '',
  neonStorageAccessKeyId: process.env.AWS_ACCESS_KEY_ID?.trim() ?? '',
  neonStorageSecretAccessKey: process.env.AWS_SECRET_ACCESS_KEY?.trim() ?? '',
  neonMusicBucket: process.env.NEON_STORAGE_BUCKET?.trim() ?? '',
  downloadPriceUgx: Number(process.env.DOWNLOAD_PRICE_UGX ?? 700),
  flutterwaveSecretKey: process.env.FLW_SECRET_KEY?.trim() ?? '',
  flutterwaveWebhookSecretHash:
    process.env.FLW_WEBHOOK_SECRET_HASH?.trim() ?? '',
  flutterwaveDefaultCustomerEmail:
    process.env.FLW_DEFAULT_CUSTOMER_EMAIL?.trim() ?? '',
};
