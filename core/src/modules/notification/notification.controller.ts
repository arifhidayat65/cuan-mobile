import Elysia, { t } from 'elysia';
import { logger } from '@/middleware/logger';
import { authGuard } from '../auth/auth-guard';
import { RegisterFcmTokenRequestDto, UnregisterFcmTokenRequestDto } from './notification.dto';
import { notificationService } from './notification.service';

export const notificationController = new Elysia({ prefix: '/api/fcm-tokens' })
  .use(authGuard)
  .post(
    '/',
    async ({ user, body, set }) => {
      logger.info({ event: 'register_fcm_token' }, 'registering FCM token');
      const created = await notificationService.registerToken({
        userId: user.id,
        token: body.token,
        platform: body.platform ?? 'android',
      });
      set.status = 201;
      return { data: created };
    },
    {
      auth: true,
      body: RegisterFcmTokenRequestDto,
      response: t.Object({
        data: t.Object({
          id: t.String(),
          token: t.String(),
          platform: t.String(),
        }),
      }),
      detail: { tags: ['Notification'] },
    },
  )
  .delete(
    '/',
    async ({ user, body, set }) => {
      logger.info({ event: 'unregister_fcm_token' }, 'removing FCM token');
      await notificationService.unregisterToken(user.id, body.token);
      set.status = 204;
    },
    {
      auth: true,
      body: UnregisterFcmTokenRequestDto,
      detail: { tags: ['Notification'] },
    },
  );
