import { metrics, requestContext } from '@cuan/elysia-logger';
import { openapi } from '@elysia/openapi';
import { cors } from '@elysiajs/cors';
import { eq, sql } from 'drizzle-orm';
import { Elysia } from 'elysia';
import { CloudflareAdapter } from 'elysia/adapter/cloudflare-worker';
import { HealthResponseDto, type HealthServiceStatus, RootResponseDto } from './app.dto';
import { db } from './db';
import { env } from './env';
import { isAllowedOrigin } from './lib/cors';
import { errorHandler } from './middleware/error-handler';
import { rateLimiter } from './middleware/rate-limiter';
import { securityHeaders } from './middleware/security-headers';
import { AuthOpenAPI, auth, session, user } from './modules/auth';
import { backupController } from './modules/backup';
import { budgetController } from './modules/budget';
import { categoryController } from './modules/category';
import { chatController } from './modules/chat/';
import { debtController } from './modules/debt';
import { financialAccountController } from './modules/financial-account';
import { insightsController } from './modules/insights';
import { notificationController } from './modules/notification';
import { receiptScanController } from './modules/receipt-scan';
import { recurringController } from './modules/recurring';
import { savingsGoalController } from './modules/savings-goal';
import { telemetryController } from './modules/telemetry';
import { transactionController } from './modules/transaction';

const startedAt = Date.now();

export const app = new Elysia({
  adapter: CloudflareAdapter,
})
  .use(
    cors({
      origin: (request: Request) => {
        const origin = request.headers.get('origin');
        if (!origin) return false;
        return isAllowedOrigin(origin);
      },
      credentials: true,
      exposeHeaders: [
        'X-Request-Id',
        'RateLimit-Limit',
        'RateLimit-Remaining',
        'RateLimit-Reset',
        'Retry-After',
        'X-RateLimit-Limit',
        'X-RateLimit-Remaining',
        'X-RateLimit-Reset',
      ],
    }),
  )
  .use(securityHeaders)
  .use(requestContext)
  .use(errorHandler)
  .use(rateLimiter)
  // Anti-enumeration for signup: intercept BEFORE mount.
  // Returns identical 200 for new and existing emails.
  .onRequest(async ({ request }) => {
    const url = new URL(request.url);
    // Fix sign-out: manually delete session from DB and clear cookie.
    // better-auth's built-in sign-out has Content-Type strictness issues.
    if (request.method === 'POST' && url.pathname === '/auth/api/sign-out') {
      const cookieHeader = request.headers.get('cookie') || '';
      const cookies = Object.fromEntries(
        cookieHeader.split(';').map(c => {
          const [k, ...v] = c.trim().split('=');
          return [k, v.join('=')];
        }),
      );
      // better-auth session cookie names
      const sessionToken =
        cookies['better-auth.session_token'] || cookies['__Secure-better-auth.session_token'];

      if (sessionToken) {
        try {
          // Cookie format is "token.signature" — DB stores the token part
          const tokenPart = sessionToken.split('.')[0];
          await db.delete(session).where(eq(session.token, tokenPart));
          // Also try full value in case DB stores it differently
          if (tokenPart !== sessionToken) {
            await db.delete(session).where(eq(session.token, sessionToken));
          }
        } catch {
          // ignore DB errors
        }
      }

      // Return with cleared cookies
      const headers = new Headers({ 'Content-Type': 'application/json' });
      headers.append(
        'Set-Cookie',
        'better-auth.session_token=; Path=/; Expires=Thu, 01 Jan 1970 00:00:00 GMT; HttpOnly; SameSite=Lax',
      );
      headers.append(
        'Set-Cookie',
        '__Secure-better-auth.session_token=; Path=/; Expires=Thu, 01 Jan 1970 00:00:00 GMT; HttpOnly; SameSite=Lax; Secure',
      );
      return new Response(JSON.stringify({ success: true }), { status: 200, headers });
    }
    if (request.method === 'POST' && url.pathname === '/auth/api/sign-up/email') {
      const body = (await request
        .clone()
        .json()
        .catch(() => null)) as {
        name?: string;
        email?: string;
        password?: string;
      } | null;

      if (!body?.email || !body?.password) {
        return new Response(JSON.stringify({ error: 'Email dan password wajib diisi' }), {
          status: 400,
          headers: { 'Content-Type': 'application/json' },
        });
      }

      // Check if user exists
      const existing = await db.select().from(user).where(eq(user.email, body.email)).limit(1);

      if (existing.length > 0) {
        // Email exists: return generic success (anti-enumeration)
        return new Response(
          JSON.stringify({
            message: 'Pendaftaran berhasil. Silakan login dengan akun Anda.',
            code: 'SIGNUP_SUCCESS',
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }

      // New email: create via better-auth API directly
      try {
        await auth.api.signUpEmail({
          body: {
            name: body.name || body.email.split('@')[0],
            email: body.email,
            password: body.password,
          },
          headers: request.headers,
        });
      } catch {
        // Even on error, return generic success to prevent enumeration
      }

      return new Response(
        JSON.stringify({
          message: 'Pendaftaran berhasil. Silakan login dengan akun Anda.',
          code: 'SIGNUP_SUCCESS',
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    }
  })
  .use(
    openapi({
      documentation: {
        components: await AuthOpenAPI.components,
        paths: await AuthOpenAPI.getPaths(),
      },
    }),
  )
  .get(
    '/',
    () => ({
      name: 'cuan-core',
      version: '0.0.0',
      description: 'Cuan backend API powered by Elysia.js',
      environment: env.NODE_ENV ?? 'development',
      health: '/health',
      timestamp: new Date().toISOString(),
    }),
    {
      response: RootResponseDto,
      detail: {
        tags: ['System'],
        summary: 'API Index',
        description: 'Get API metadata and service information',
      },
    },
  )
  .get(
    '/health',
    async ({ set }) => {
      let dbStatus: HealthServiceStatus;
      try {
        const start = performance.now();
        await db.run(sql`SELECT 1`);
        const latencyMs = Math.round(performance.now() - start);
        dbStatus = {
          status: 'healthy',
          latencyMs,
        };
      } catch (error) {
        dbStatus = {
          status: 'unhealthy',
          error: error instanceof Error ? error.message : 'Database check failed',
        };
      }

      const isHealthy = dbStatus.status === 'healthy';
      if (!isHealthy) {
        set.status = 503;
      }

      return {
        status: isHealthy ? 'ok' : 'degraded',
        timestamp: new Date().toISOString(),
        uptime:
          typeof process !== 'undefined' && typeof process.uptime === 'function'
            ? Math.floor(process.uptime())
            : Math.floor((Date.now() - startedAt) / 1000),
        environment: env.NODE_ENV ?? 'development',
        services: {
          database: dbStatus,
        },
      };
    },
    {
      response: {
        200: HealthResponseDto,
        503: HealthResponseDto,
      },
      detail: {
        tags: ['System'],
        summary: 'Health Check',
        description: 'Check service health and database connectivity',
      },
    },
  )
  .get(
    '/metrics',
    ({ request, set }) => {
      const secret = process.env.METRICS_SECRET;
      // Secure by default: deny if no secret configured.
      const authHeader = request.headers.get('authorization');
      if (!secret || authHeader !== `Bearer ${secret}`) {
        set.status = 401;
        return { error: 'Unauthorized', code: 'UNAUTHORIZED' };
      }
      return metrics.getSnapshot();
    },
    {
      detail: {
        tags: ['System'],
        summary: 'Metrics',
        description: 'Exposes in-memory RED and AI metrics snapshot',
      },
    },
  )
  .mount('/auth', auth.handler)
  .use(chatController)
  .use(financialAccountController)
  .use(categoryController)
  .use(budgetController)
  .use(insightsController)
  .use(transactionController)
  .use(receiptScanController)
  .use(notificationController)
  .use(recurringController)
  .use(savingsGoalController)
  .use(debtController)
  .use(backupController)
  .use(telemetryController);

app.compile();

export type App = typeof app;
