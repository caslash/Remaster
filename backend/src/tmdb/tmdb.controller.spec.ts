// RMSTR-56: GET /search?q= as the client sees it on the wire. The service is
// mocked; these specs cover validation, what reaches the service, and the
// status codes. The RetryAfterExceptionFilter is registered the same way
// AppModule registers it (APP_FILTER), so the 503 + Retry-After path is real.
//
// RMSTR-82: GET /titles/tv/:tmdbId, the same way, plus its cache. The
// CacheModule here is a fresh in-memory one per test, with the same kind of
// store TmdbModule registers, so CacheInterceptor and @CacheTTL are real.

import { RetryableServiceUnavailableException } from '@/common/exceptions/retryable-service-unavailable.exception';
import { RetryAfterExceptionFilter } from '@/common/filters/retry-after.filter';
import { TmdbService } from '@/tmdb/tmdb.service';
import { TVDetails } from '@/tmdb/types/tvdetails';
import { TitleResponse } from '@/upc/types/title';
import {
  BadGatewayException,
  GatewayTimeoutException,
  INestApplication,
  NotFoundException,
} from '@nestjs/common';
import { CacheModule } from '@nestjs/cache-manager';
import { KeyvCacheableMemory } from 'cacheable';
import { APP_FILTER } from '@nestjs/core';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { TmdbController } from './tmdb.controller';

describe('TmdbController', () => {
  let controller: TmdbController;
  let app: INestApplication<App>;
  let mockTmdbService: { searchTitle: jest.Mock; getTVDetails: jest.Mock };

  const homeAlone: TitleResponse = {
    tmdbId: '771',
    kind: 'movie',
    name: 'Home Alone',
    year: 1990,
    imdbId: undefined,
    posterURL:
      'https://image.tmdb.org/t/p/w500/onTSipZ8R3bliBdKfPtsDuHTdlL.jpg',
  };

  beforeEach(async () => {
    mockTmdbService = {
      searchTitle: jest.fn().mockResolvedValue([]),
      getTVDetails: jest.fn(),
    };

    const module: TestingModule = await Test.createTestingModule({
      imports: [
        CacheModule.register({
          stores: [new KeyvCacheableMemory({ lruSize: 3000 })],
        }),
      ],
      controllers: [TmdbController],
      providers: [
        { provide: TmdbService, useValue: mockTmdbService },
        { provide: APP_FILTER, useClass: RetryAfterExceptionFilter },
      ],
    }).compile();

    controller = module.get<TmdbController>(TmdbController);
    app = module.createNestApplication();
    await app.init();
  });

  afterEach(async () => {
    await app.close();
  });

  it('should be defined', () => {
    expect(controller).toBeDefined();
  });

  describe('valid queries', () => {
    it('should pass the search text to the service and return its results', async () => {
      mockTmdbService.searchTitle.mockResolvedValue([homeAlone]);

      const response = await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'Home Alone' })
        .expect(200);

      expect(mockTmdbService.searchTitle).toHaveBeenCalledWith('Home Alone');
      expect(response.body).toEqual([
        {
          tmdbId: '771',
          kind: 'movie',
          name: 'Home Alone',
          year: 1990,
          posterURL: homeAlone.posterURL,
        },
      ]);
    });

    it('should accept a query of exactly 2 characters', async () => {
      await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'Up' })
        .expect(200);

      expect(mockTmdbService.searchTitle).toHaveBeenCalledWith('Up');
    });

    it('should trim surrounding whitespace before calling the service', async () => {
      await request(app.getHttpServer())
        .get('/search')
        .query({ q: '  Up  ' })
        .expect(200);

      expect(mockTmdbService.searchTitle).toHaveBeenCalledWith('Up');
    });

    it('should pass punctuation and non-ASCII text through unchanged', async () => {
      await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'AC/DC & Amélie?' })
        .expect(200);

      expect(mockTmdbService.searchTitle).toHaveBeenCalledWith(
        'AC/DC & Amélie?',
      );
    });

    it('should return an empty array when nothing matches', async () => {
      const response = await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'Zzyzx Road' })
        .expect(200);

      expect(response.body).toEqual([]);
    });
  });

  describe('invalid queries', () => {
    it.each([
      ['missing', '/search'],
      ['empty', '/search?q='],
      ['1 character', '/search?q=a'],
      ['only whitespace', '/search?q=%20%20%20'],
      ['1 character after trimming', '/search?q=%20a%20'],
      ['given twice', '/search?q=Home&q=Alone'],
    ])(
      'should return 400 without calling TMDB when q is %s',
      async (_, path) => {
        await request(app.getHttpServer()).get(path).expect(400);

        expect(mockTmdbService.searchTitle).not.toHaveBeenCalled();
      },
    );

    it('should not serve the old /tmdb/search/:text route', async () => {
      await request(app.getHttpServer())
        .get('/tmdb/search/Home%20Alone')
        .expect(404);

      expect(mockTmdbService.searchTitle).not.toHaveBeenCalled();
    });
  });

  describe('upstream errors', () => {
    it('should return 503 with Retry-After when TMDB rate-limits', async () => {
      mockTmdbService.searchTitle.mockRejectedValue(
        new RetryableServiceUnavailableException(2),
      );

      const response = await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'Home Alone' })
        .expect(503);

      expect(response.headers['retry-after']).toBe('2');
      expect(response.body).toMatchObject({ statusCode: 503 });
    });

    it("should send the exception's Retry-After seconds as the header", async () => {
      mockTmdbService.searchTitle.mockRejectedValue(
        new RetryableServiceUnavailableException(7),
      );

      const response = await request(app.getHttpServer())
        .get('/search')
        .query({ q: 'Home Alone' })
        .expect(503);

      expect(response.headers['retry-after']).toBe('7');
    });

    it.each([
      [502, new BadGatewayException('TMDB returned an error')],
      [504, new GatewayTimeoutException('TMDB request timed out')],
    ])(
      'should return %i with no Retry-After for other TMDB failures',
      async (status, thrown) => {
        mockTmdbService.searchTitle.mockRejectedValue(thrown);

        const response = await request(app.getHttpServer())
          .get('/search')
          .query({ q: 'Home Alone' })
          .expect(status);

        expect(response.headers).not.toHaveProperty('retry-after');
      },
    );
  });

  describe('GET /titles/tv/:tmdbId (RMSTR-82)', () => {
    const wandaVision: TVDetails = {
      tmdbId: '85271',
      kind: 'tv',
      seasonCount: 1,
    };
    const DAY_MS = 24 * 60 * 60 * 1000;

    beforeEach(() => {
      mockTmdbService.getTVDetails.mockResolvedValue(wandaVision);
    });

    describe('valid IDs', () => {
      it('passes the ID to the service as a number and returns its details', async () => {
        const response = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledWith(85271);
        expect(response.body).toEqual({
          tmdbId: '85271',
          kind: 'tv',
          seasonCount: 1,
        });
      });

      it('leaves seasonCount out of the body when the service has none', async () => {
        mockTmdbService.getTVDetails.mockResolvedValue({
          tmdbId: '85271',
          kind: 'tv',
          seasonCount: undefined,
        });

        const response = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(response.body).toEqual({ tmdbId: '85271', kind: 'tv' });
        expect(response.body).not.toHaveProperty('seasonCount');
      });

      it('accepts leading zeros and drops them', async () => {
        await request(app.getHttpServer()).get('/titles/tv/007').expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledWith(7);
      });
    });

    describe('invalid IDs', () => {
      it.each([
        ['a word', 'abc'],
        ['a decimal', '1.5'],
        ['exponent notation', '1e3'],
        ['zero', '0'],
        ['negative', '-1'],
        ['negative zero', '-0'],
        ['digits with trailing junk', '12abc'],
        ['an encoded path', '..%2Fsearch%2Fmulti%3Fquery%3Dx'],
      ])(
        'returns 400 without calling TMDB when the ID is %s',
        async (_, id) => {
          await request(app.getHttpServer())
            .get(`/titles/tv/${id}`)
            .expect(400);

          expect(mockTmdbService.getTVDetails).not.toHaveBeenCalled();
        },
      );

      it('has no route for movies', async () => {
        await request(app.getHttpServer()).get('/titles/movie/771').expect(404);

        expect(mockTmdbService.getTVDetails).not.toHaveBeenCalled();
      });
    });

    describe('errors', () => {
      it('returns 404 when TMDB does not know the show', async () => {
        mockTmdbService.getTVDetails.mockRejectedValue(new NotFoundException());

        await request(app.getHttpServer())
          .get('/titles/tv/999999999')
          .expect(404);
      });

      it('returns 503 with Retry-After when TMDB rate-limits', async () => {
        mockTmdbService.getTVDetails.mockRejectedValue(
          new RetryableServiceUnavailableException(7),
        );

        const response = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(503);

        expect(response.headers['retry-after']).toBe('7');
        expect(response.body).toMatchObject({ statusCode: 503 });
      });

      it.each([
        [502, new BadGatewayException('TMDB returned an error')],
        [504, new GatewayTimeoutException('TMDB request timed out')],
      ])(
        'returns %i with no Retry-After for other TMDB failures',
        async (status, thrown) => {
          mockTmdbService.getTVDetails.mockRejectedValue(thrown);

          const response = await request(app.getHttpServer())
            .get('/titles/tv/85271')
            .expect(status);

          expect(response.headers).not.toHaveProperty('retry-after');
        },
      );
    });

    describe('cache', () => {
      afterEach(() => {
        jest.restoreAllMocks();
      });

      it('answers a repeat request for the same show without calling the service', async () => {
        await request(app.getHttpServer()).get('/titles/tv/85271').expect(200);
        const response = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(1);
        expect(response.body).toEqual({
          tmdbId: '85271',
          kind: 'tv',
          seasonCount: 1,
        });
      });

      it('keeps one entry per show', async () => {
        mockTmdbService.getTVDetails.mockImplementation((id: number) =>
          Promise.resolve({
            tmdbId: `${id}`,
            kind: 'tv',
            seasonCount: id % 10,
          }),
        );

        const first = await request(app.getHttpServer())
          .get('/titles/tv/1403')
          .expect(200);
        const second = await request(app.getHttpServer())
          .get('/titles/tv/1405')
          .expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(2);
        expect(first.body).toMatchObject({ tmdbId: '1403', seasonCount: 3 });
        expect(second.body).toMatchObject({ tmdbId: '1405', seasonCount: 5 });
      });

      it('caches a show with no season count', async () => {
        mockTmdbService.getTVDetails.mockResolvedValue({
          tmdbId: '85271',
          kind: 'tv',
          seasonCount: undefined,
        });

        await request(app.getHttpServer()).get('/titles/tv/85271').expect(200);
        await request(app.getHttpServer()).get('/titles/tv/85271').expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(1);
      });

      it.each([
        ['a 404', new NotFoundException()],
        ['a 503', new RetryableServiceUnavailableException(2)],
        ['a 502', new BadGatewayException('TMDB returned an error')],
        ['a 504', new GatewayTimeoutException('TMDB request timed out')],
      ])('does not cache %s', async (_, thrown) => {
        mockTmdbService.getTVDetails.mockRejectedValueOnce(thrown);

        await request(app.getHttpServer()).get('/titles/tv/85271');
        const response = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(2);
        expect(response.body).toMatchObject({ seasonCount: 1 });
      });

      it('serves the cached count until 24 hours have passed', async () => {
        const start = Date.now();
        const now = jest.spyOn(Date, 'now').mockReturnValue(start);
        await request(app.getHttpServer()).get('/titles/tv/85271').expect(200);

        mockTmdbService.getTVDetails.mockResolvedValue({
          ...wandaVision,
          seasonCount: 2,
        });
        now.mockReturnValue(start + DAY_MS - 60_000);
        const beforeExpiry = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(beforeExpiry.body).toMatchObject({ seasonCount: 1 });
        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(1);
      });

      it('asks the service again after 24 hours, so a new season shows up', async () => {
        const start = Date.now();
        const now = jest.spyOn(Date, 'now').mockReturnValue(start);
        await request(app.getHttpServer()).get('/titles/tv/85271').expect(200);

        mockTmdbService.getTVDetails.mockResolvedValue({
          ...wandaVision,
          seasonCount: 2,
        });
        now.mockReturnValue(start + DAY_MS + 1);
        const afterExpiry = await request(app.getHttpServer())
          .get('/titles/tv/85271')
          .expect(200);

        expect(mockTmdbService.getTVDetails).toHaveBeenCalledTimes(2);
        expect(afterExpiry.body).toMatchObject({ seasonCount: 2 });
      });
    });
  });

  // RMSTR-82: only the TV details route is cached.
  it('does not cache title search', async () => {
    await request(app.getHttpServer())
      .get('/search')
      .query({ q: 'Home Alone' })
      .expect(200);
    await request(app.getHttpServer())
      .get('/search')
      .query({ q: 'Home Alone' })
      .expect(200);

    expect(mockTmdbService.searchTitle).toHaveBeenCalledTimes(2);
  });
});
