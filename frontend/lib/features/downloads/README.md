# Downloads

The music catalog in `lib/screens/music_screen.dart` starts Flutterwave Uganda
Mobile Money charges for MTN and Airtel. Buyers enter their network, phone
number, then approve the prompt in Flutterwave's payment flow. Flutterwave
requires an email on each charge, so the server uses the configured business
email; buyers do not need to provide one.

Before enabling payments, set `FLW_SECRET_KEY`, `FLW_WEBHOOK_SECRET_HASH`, and
`FLW_DEFAULT_CUSTOMER_EMAIL` in the backend environment. Provider receipts may
go to the configured business inbox, not the buyer. Configure the matching
webhook secret hash in the Flutterwave dashboard and set its URL to
`https://<your-api-host>/api/payments/flutterwave/webhook`. The server verifies
each notification with Flutterwave before issuing a short-lived download key.

Use Flutterwave test credentials first. Live payments will not work until
merchant onboarding, credentials, and the public webhook URL are configured.
