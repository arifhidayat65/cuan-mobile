import { t } from 'elysia';

export const RegisterFcmTokenRequestDto = t.Object({
  token: t.String({ minLength: 1, maxLength: 4096 }),
  platform: t.Optional(t.String({ minLength: 1, maxLength: 32 })),
});

export const UnregisterFcmTokenRequestDto = t.Object({
  token: t.String({ minLength: 1, maxLength: 4096 }),
});
