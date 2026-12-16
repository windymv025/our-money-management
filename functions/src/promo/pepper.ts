// The Secret Manager secret that keys every promo code HMAC (Story 18.6,
// AD-33). Commands that read it list it in their `secrets`; tests set
// `process.env.PROMO_CODE_PEPPER`.
import { defineSecret } from 'firebase-functions/params';

export const PROMO_CODE_PEPPER = defineSecret('PROMO_CODE_PEPPER');
