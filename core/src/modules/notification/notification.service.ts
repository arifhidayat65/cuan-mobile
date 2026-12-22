import { and, eq } from 'drizzle-orm';
import { db } from '@/db';
import { env } from '@/env';
import { logger } from '@/middleware/logger';
import { budgetService } from '@/modules/budget/budget.service';
import { fcmTokens } from './notification.schema';
import type { PushMessage, RegisterFcmTokenInput } from './notification.types';

type ServiceAccount = {
  project_id: string;
  private_key: string;
  client_email: string;
};

let cachedAccessToken: { token: string; expiresAt: number } | null = null;

function base64UrlEncode(input: string | Uint8Array): string {
  const bytes = typeof input === 'string' ? new TextEncoder().encode(input) : input;
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace('-----BEGIN PRIVATE KEY-----', '')
    .replace('-----END PRIVATE KEY-----', '')
    .replace(/\s/g, '');
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

/** Mint a Google OAuth2 access token from the service account (FCM HTTP v1). */
async function getAccessToken(sa: ServiceAccount): Promise<string> {
  if (cachedAccessToken && cachedAccessToken.expiresAt > Date.now() + 60_000) {
    return cachedAccessToken.token;
  }

  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  );
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const assertion = `${header}.${claims}.${base64UrlEncode(new Uint8Array(signature))}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
  });
  if (!res.ok) {
    throw new Error(`FCM OAuth token request failed: ${res.status}`);
  }
  const data = (await res.json()) as { access_token: string; expires_in: number };
  cachedAccessToken = {
    token: data.access_token,
    expiresAt: Date.now() + data.expires_in * 1000,
  };
  return data.access_token;
}

export class NotificationService {
  /** Register (or refresh) a device push token for the user. */
  async registerToken(input: RegisterFcmTokenInput) {
    // One token belongs to exactly one user — move it if the user changed.
    await db.delete(fcmTokens).where(eq(fcmTokens.token, input.token));
    const [created] = await db
      .insert(fcmTokens)
      .values({ userId: input.userId, token: input.token, platform: input.platform })
      .returning({ id: fcmTokens.id, token: fcmTokens.token, platform: fcmTokens.platform });
    logger.info(
      { event: 'fcm_token_registered', userId: input.userId, platform: input.platform },
      'FCM device token registered',
    );
    return created;
  }

  /** Remove a device push token (e.g. on logout). */
  async unregisterToken(userId: string, token: string) {
    const [deleted] = await db
      .delete(fcmTokens)
      .where(and(eq(fcmTokens.userId, userId), eq(fcmTokens.token, token)))
      .returning({ id: fcmTokens.id });
    if (deleted) {
      logger.info({ event: 'fcm_token_removed', userId }, 'FCM device token removed');
    }
    return deleted ?? null;
  }

  /**
   * Send a push notification to all of the user's devices via FCM HTTP v1.
   * Silently skips when FCM isn't configured or the user has no tokens.
   */
  async sendPushToUser(userId: string, message: PushMessage): Promise<void> {
    const projectId = env.FCM_PROJECT_ID;
    const serviceAccountJson = env.FCM_SERVICE_ACCOUNT_JSON;
    if (!projectId || !serviceAccountJson) {
      logger.warn(
        { event: 'fcm_not_configured', userId },
        'FCM not configured — skipping push notification',
      );
      return;
    }

    const tokens = await db
      .select({ token: fcmTokens.token })
      .from(fcmTokens)
      .where(eq(fcmTokens.userId, userId));
    if (tokens.length === 0) {
      logger.debug({ event: 'fcm_no_tokens', userId }, 'No FCM tokens for user — skipping');
      return;
    }

    let accessToken: string;
    try {
      accessToken = await getAccessToken(JSON.parse(serviceAccountJson) as ServiceAccount);
    } catch (error) {
      logger.error(
        { event: 'fcm_auth_failed', error: error instanceof Error ? error.message : error },
        'Failed to mint FCM access token',
      );
      return;
    }

    await Promise.all(
      tokens.map(async ({ token }) => {
        try {
          const res = await fetch(
            `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
            {
              method: 'POST',
              headers: {
                Authorization: `Bearer ${accessToken}`,
                'Content-Type': 'application/json',
              },
              body: JSON.stringify({
                message: {
                  token,
                  notification: { title: message.title, body: message.body },
                  data: message.data ?? {},
                  android: {
                    priority: 'HIGH',
                    notification: { channel_id: 'cuan_channel' },
                  },
                },
              }),
            },
          );
          if (!res.ok) {
            // Stale/invalid tokens: drop them so future sends stay clean.
            const errorBody = (await res.json().catch(() => null)) as {
              error?: { status?: string };
            } | null;
            const status = errorBody?.error?.status;
            if (status === 'NOT_FOUND' || status === 'INVALID_ARGUMENT') {
              await db.delete(fcmTokens).where(eq(fcmTokens.token, token));
              logger.info({ event: 'fcm_stale_token_removed', userId }, 'Removed stale FCM token');
            } else {
              logger.warn(
                { event: 'fcm_send_failed', userId, status: res.status },
                'FCM send failed',
              );
            }
          }
        } catch (error) {
          logger.warn(
            {
              event: 'fcm_send_error',
              userId,
              error: error instanceof Error ? error.message : error,
            },
            'FCM send errored',
          );
        }
      }),
    );
  }

  /**
   * Budget trigger: notify when spending crosses 90% of a category budget.
   * Called after an expense transaction is created (fire-and-forget).
   */
  async notifyIfBudgetNearLimit(userId: string, categoryId: number, month: string): Promise<void> {
    try {
      const budgets = await budgetService.listWithProgress(userId, month);
      const budget = budgets.find(b => b.categoryId === categoryId);
      if (!budget || budget.percentUsed < 90) return;

      const percent = Math.round(budget.percentUsed);
      const title = budget.isOverBudget ? 'Budget jebol!' : 'Budget hampir habis';
      const body = budget.isOverBudget
        ? `${budget.categoryLabel}: pengeluaran sudah ${percent}% dari budget bulan ini.`
        : `${budget.categoryLabel}: sudah ${percent}% terpakai bulan ini.`;

      await this.sendPushToUser(userId, {
        title,
        body,
        data: { route: '/budgets', budgetId: budget.id },
      });
    } catch (error) {
      // Notifications must never break the transaction flow.
      logger.warn(
        {
          event: 'budget_notify_failed',
          userId,
          error: error instanceof Error ? error.message : error,
        },
        'Budget push notification failed',
      );
    }
  }
}

export const notificationService = new NotificationService();
