import Elysia from 'elysia';
import { BadRequestError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { toMonthString } from '@/modules/budget/budget.types';
import { authGuard } from '../auth/auth-guard';
import { HealthScoreQueryDto, HealthScoreResponseDto } from './insights.dto';
import { insightsService } from './insights.service';

export const insightsController = new Elysia({ prefix: '/api/insights' }).use(authGuard).get(
  '/health-score',
  async ({ user, query }) => {
    const month = query.month ?? toMonthString();
    logger.info({ event: 'get_health_score', month }, 'computing health score');
    try {
      const data = await insightsService.healthScore(user.id, month);
      return { data };
    } catch (err) {
      if (err instanceof Error && err.message.startsWith('Invalid month')) {
        throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
      }
      throw err;
    }
  },
  {
    auth: true,
    query: HealthScoreQueryDto,
    response: HealthScoreResponseDto,
    detail: { tags: ['Insights'] },
  },
);
