import { RetryableServiceUnavailableException } from '@/common/exceptions/retryable-service-unavailable.exception';
import { TmdbService } from '@/tmdb/tmdb.service';
import { PosterSize } from '@/upc/types/poster-size';
import {
  BadGatewayException,
  GatewayTimeoutException,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, TestingModule } from '@nestjs/testing';

import tmdbEmpty from '../upc/mock/tmdbempty.json';
import tmdbMovie from '../upc/mock/tmdbmovie.json';
import tmdbTV from '../upc/mock/tmdbtv.json';
import multiSearch from './mock/multi-search.json';
import wandaVisionDetails from './mock/wandavision.json';

const BASE_URL = 'https://tmdb.test/3';
const TOKEN = 'test-token';
const ZOOTOPIA_IMDB = 'tt26443597';
const WANDAVISION_IMDB = 'tt9140560';

describe('TMDBService', () => {
  let service: TmdbService;
  let warn: jest.SpyInstance;
  let error: jest.SpyInstance;

  const mockConfigService = {
    getOrThrow: jest.fn((key: string) => {
      const env: Record<string, string> = {
        TMDB_BASE_URL: BASE_URL,
        TMDB_READ_ACCESS_TOKEN: TOKEN,
      };

      if (!(key in env)) throw new Error(`Missing config key: ${key}`);
      return env[key];
    }),
  };

  const respondWithBody = (
    body: string,
    status = 200,
    headers: Record<string, string> = {},
  ) => {
    global.fetch = jest.fn().mockResolvedValueOnce({
      ok: status >= 200 && status < 300,
      status,
      statusText: 'status text',
      headers: new Headers(headers),
      text: () => Promise.resolve(body),
    });
  };

  const respondWithJSON = (
    json: unknown,
    status = 200,
    headers: Record<string, string> = {},
  ) => respondWithBody(JSON.stringify(json), status, headers);

  /** The exception a call rejects with, so its fields can be inspected. */
  const rejectionOf = async (promise: Promise<unknown>): Promise<unknown> => {
    try {
      await promise;
    } catch (thrown) {
      return thrown;
    }
    throw new Error('Expected the call to reject, but it resolved');
  };

  /** Every argument passed to the logger, flattened to strings. */
  const loggedText = (): string =>
    [...(warn.mock.calls as unknown[][]), ...(error.mock.calls as unknown[][])]
      .flat()
      .map((arg) => String(arg))
      .join('\n');

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        TmdbService,
        { provide: ConfigService, useValue: mockConfigService },
      ],
    }).compile();

    service = module.get<TmdbService>(TmdbService);
    warn = jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    error = jest.spyOn(Logger.prototype, 'error').mockImplementation();
  });

  afterEach(() => {
    jest.restoreAllMocks();
  });

  it('should be defined', () => {
    expect(service).toBeDefined();
  });

  describe('request', () => {
    it('sends only the IMDb ID and the bearer token to /find', async () => {
      respondWithJSON(tmdbMovie);

      await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(global.fetch).toHaveBeenCalledTimes(1);
      const [url, init] = (global.fetch as jest.Mock).mock.calls[0] as [
        string,
        RequestInit,
      ];
      expect(url).toBe(
        `${BASE_URL}/find/${ZOOTOPIA_IMDB}?external_source=imdb_id`,
      );
      expect(init.method).toBe('GET');
      expect(init.headers).toEqual({ Authorization: `Bearer ${TOKEN}` });
      expect(init.signal).toBeInstanceOf(AbortSignal);
    });
  });

  describe('match', () => {
    it('maps a movie result', async () => {
      respondWithJSON(tmdbMovie);

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(title).toMatchObject({
        tmdbId: '1084242',
        kind: 'movie',
        name: 'Zootopia 2',
        year: 2025,
        imdbId: ZOOTOPIA_IMDB,
        posterPath: '/oJ7g2CifqpStmoYQyaLQgEU32qO.jpg',
      });
    });

    it('maps a TV result using name and first_air_date', async () => {
      respondWithJSON(tmdbTV);

      const title = await service.getTitle(WANDAVISION_IMDB, 'tv');

      expect(title).toMatchObject({
        tmdbId: '85271',
        kind: 'tv',
        name: 'WandaVision',
        year: 2021,
        imdbId: WANDAVISION_IMDB,
        posterPath: '/ijWWwINc8h71NQ8j1LTJMFSj5wr.jpg',
      });
    });

    it('returns the TMDB ID as a string', async () => {
      respondWithJSON(tmdbMovie);

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(typeof title?.tmdbId).toBe('string');
    });

    it('keeps the whole TMDB response as raw, not just the chosen entry', async () => {
      respondWithJSON(tmdbTV);

      const title = await service.getTitle(WANDAVISION_IMDB, 'tv');

      expect(title?.raw).toEqual(tmdbTV);
    });

    it('leaves year undefined when the date is missing', async () => {
      const [entry] = tmdbMovie.movie_results;
      respondWithJSON({
        ...tmdbMovie,
        movie_results: [{ ...entry, release_date: undefined }],
      });

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(title).toBeDefined();
      expect(title?.year).toBeUndefined();
    });

    it('leaves year undefined and warns when the date is not YYYY-MM-DD', async () => {
      const [entry] = tmdbMovie.movie_results;
      respondWithJSON({
        ...tmdbMovie,
        movie_results: [{ ...entry, release_date: 'Nov 26, 2025' }],
      });

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(title).toBeDefined();
      expect(title?.year).toBeUndefined();
      expect(warn).toHaveBeenCalled();
    });

    it('leaves posterPath undefined when poster_path is null', async () => {
      const [entry] = tmdbMovie.movie_results;
      respondWithJSON({
        ...tmdbMovie,
        movie_results: [{ ...entry, poster_path: null }],
      });

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(title).toBeDefined();
      expect(title?.posterPath).toBeUndefined();
    });

    it('takes kind from the list when media_type is missing', async () => {
      const [entry] = tmdbTV.tv_results;
      respondWithJSON({
        ...tmdbTV,
        tv_results: [{ ...entry, media_type: undefined }],
      });

      const title = await service.getTitle(WANDAVISION_IMDB, 'tv');

      expect(title?.kind).toBe('tv');
    });
  });

  describe('choosing between movie and TV results', () => {
    const bothLists = {
      ...tmdbMovie,
      tv_results: tmdbTV.tv_results,
    };

    it('uses the movie list when kind is undefined and only movies match', async () => {
      respondWithJSON(tmdbMovie);

      const title = await service.getTitle(ZOOTOPIA_IMDB, undefined);

      expect(title?.kind).toBe('movie');
      expect(title?.name).toBe('Zootopia 2');
    });

    it('uses the TV list when kind is undefined and only TV matches', async () => {
      respondWithJSON(tmdbTV);

      const title = await service.getTitle(WANDAVISION_IMDB, undefined);

      expect(title?.kind).toBe('tv');
      expect(title?.name).toBe('WandaVision');
    });

    it('prefers the movie result when kind is undefined and both lists match', async () => {
      respondWithJSON(bothLists);

      const title = await service.getTitle(ZOOTOPIA_IMDB, undefined);

      expect(title?.kind).toBe('movie');
    });

    it('prefers the hinted kind when both lists match (tv)', async () => {
      respondWithJSON(bothLists);

      const title = await service.getTitle(WANDAVISION_IMDB, 'tv');

      expect(title?.kind).toBe('tv');
      expect(warn).not.toHaveBeenCalled();
    });

    it('prefers the hinted kind when both lists match (movie)', async () => {
      respondWithJSON(bothLists);

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'movie');

      expect(title?.kind).toBe('movie');
      expect(warn).not.toHaveBeenCalled();
    });

    it('falls back to the movie result and warns when kind is tv', async () => {
      respondWithJSON(tmdbMovie);

      const title = await service.getTitle(ZOOTOPIA_IMDB, 'tv');

      expect(title?.kind).toBe('movie');
      expect(warn).toHaveBeenCalledTimes(1);
    });

    it('falls back to the TV result and warns when kind is movie', async () => {
      respondWithJSON(tmdbTV);

      const title = await service.getTitle(WANDAVISION_IMDB, 'movie');

      expect(title?.kind).toBe('tv');
      expect(warn).toHaveBeenCalledTimes(1);
    });
  });

  describe('no match', () => {
    it.each([['movie' as const], ['tv' as const], [undefined]])(
      'returns undefined when both lists are empty (kind %s)',
      async (kind) => {
        respondWithJSON(tmdbEmpty);

        await expect(service.getTitle(ZOOTOPIA_IMDB, kind)).resolves.toBe(
          undefined,
        );
      },
    );

    it('returns undefined when the entry has no id', async () => {
      const [entry] = tmdbMovie.movie_results;
      respondWithJSON({
        ...tmdbMovie,
        movie_results: [{ ...entry, id: undefined }],
      });

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).resolves.toBe(
        undefined,
      );
    });

    it('returns undefined when the movie entry has no title', async () => {
      const [entry] = tmdbMovie.movie_results;
      respondWithJSON({
        ...tmdbMovie,
        movie_results: [{ ...entry, title: undefined }],
      });

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).resolves.toBe(
        undefined,
      );
    });

    it('returns undefined when the TV entry has no name', async () => {
      const [entry] = tmdbTV.tv_results;
      respondWithJSON({
        ...tmdbTV,
        tv_results: [{ ...entry, name: undefined }],
      });

      await expect(service.getTitle(WANDAVISION_IMDB, 'tv')).resolves.toBe(
        undefined,
      );
    });

    it('returns undefined when the entry is null', async () => {
      respondWithJSON({ ...tmdbMovie, movie_results: [null] });

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).resolves.toBe(
        undefined,
      );
    });
  });

  describe('upstream failure', () => {
    it('throws GatewayTimeout when the request times out', async () => {
      global.fetch = jest
        .fn()
        .mockRejectedValueOnce(
          new DOMException(
            'The operation was aborted due to timeout',
            'TimeoutError',
          ),
        );

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        GatewayTimeoutException,
      );
      expect(error).toHaveBeenCalled();
    });

    it('throws GatewayTimeout when reading the body times out', async () => {
      global.fetch = jest.fn().mockResolvedValueOnce({
        ok: true,
        status: 200,
        text: () =>
          Promise.reject(
            new DOMException(
              'The operation was aborted due to timeout',
              'TimeoutError',
            ),
          ),
      });

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        GatewayTimeoutException,
      );
    });

    it('throws BadGateway and logs the cause code on a network error', async () => {
      global.fetch = jest.fn().mockRejectedValueOnce(
        new TypeError('fetch failed', {
          cause: { code: 'ECONNREFUSED' },
        }),
      );

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        BadGatewayException,
      );
      expect(loggedText()).toContain('ECONNREFUSED');
    });

    it('throws BadGateway on a network error with no cause', async () => {
      global.fetch = jest
        .fn()
        .mockRejectedValueOnce(new TypeError('fetch failed'));

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        BadGatewayException,
      );
    });

    // 429 is a rate limit, not a failure: see 'rate limiting' below.
    it.each([[401], [404], [500], [503]])(
      'throws BadGateway when TMDB responds with %i',
      async (status) => {
        respondWithJSON({ status_code: 7, success: false }, status);

        await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
          BadGatewayException,
        );
      },
    );

    it('throws BadGateway when the body is not JSON', async () => {
      respondWithBody('<html><head><title>Zootopia 2</title></head></html>');

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        BadGatewayException,
      );
    });

    it.each([
      ['an array', []],
      ['a string', 'Zootopia 2'],
      ['a number', 42],
      ['null', null],
    ])('throws BadGateway when the JSON is %s', async (_, json) => {
      respondWithJSON(json);

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        BadGatewayException,
      );
    });

    it('throws BadGateway when tv_results is missing', async () => {
      const withoutTV: Record<string, unknown> = { ...tmdbMovie };
      delete withoutTV.tv_results;
      respondWithJSON(withoutTV);

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        BadGatewayException,
      );
    });

    it('throws BadGateway when movie_results is not an array', async () => {
      respondWithJSON({ ...tmdbTV, movie_results: {} });

      await expect(service.getTitle(WANDAVISION_IMDB, 'tv')).rejects.toThrow(
        BadGatewayException,
      );
    });

    it('does not put upstream details in the client-facing message', async () => {
      global.fetch = jest.fn().mockRejectedValueOnce(
        new TypeError('fetch failed', {
          cause: { code: 'ECONNREFUSED' },
        }),
      );

      await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
        'TMDB request failed',
      );
    });
  });

  // RMSTR-56: a TMDB 429 must reach the client as a retryable status, not as
  // a 502 or an empty result. Both TMDB calls share the same handling.
  describe('rate limiting', () => {
    const calls: [string, (service: TmdbService) => Promise<unknown>][] = [
      ['getTitle', (s) => s.getTitle(ZOOTOPIA_IMDB, 'movie')],
      ['searchTitle', (s) => s.searchTitle('Home Alone')],
      ['getTVDetails', (s) => s.getTVDetails(85271)],
    ];

    it.each(calls)(
      '%s throws RetryableServiceUnavailable when TMDB responds with 429',
      async (_, call) => {
        respondWithJSON({ status_code: 25, success: false }, 429);

        await expect(call(service)).rejects.toThrow(
          RetryableServiceUnavailableException,
        );
      },
    );

    it.each(calls)(
      '%s defaults Retry-After to 2 seconds when TMDB sends none',
      async (_, call) => {
        respondWithJSON({ status_code: 25, success: false }, 429);

        const thrown = await rejectionOf(call(service));

        expect(thrown).toBeInstanceOf(RetryableServiceUnavailableException);
        expect(
          String((thrown as RetryableServiceUnavailableException).retryAfter),
        ).toBe('2');
      },
    );

    it.each(calls)(
      "%s forwards TMDB's Retry-After when it is a number of seconds",
      async (_, call) => {
        respondWithJSON({ status_code: 25, success: false }, 429, {
          'Retry-After': '5',
        });

        const thrown = await rejectionOf(call(service));

        expect(
          String((thrown as RetryableServiceUnavailableException).retryAfter),
        ).toBe('5');
      },
    );

    // Decided 2026-11-25: TMDB's value is accepted only as whole seconds and
    // clamped to 1–30. Anything that isn't whole seconds falls back to 2.
    describe("checking TMDB's Retry-After", () => {
      const retryAfterFor = async (header: string): Promise<number> => {
        respondWithJSON({ status_code: 25, success: false }, 429, {
          'Retry-After': header,
        });
        const thrown = await rejectionOf(service.searchTitle('Home Alone'));
        expect(thrown).toBeInstanceOf(RetryableServiceUnavailableException);
        return Number(
          (thrown as RetryableServiceUnavailableException).retryAfter,
        );
      };

      it.each([
        ['1', 1],
        ['5', 5],
        ['30', 30],
        ['05', 5],
      ])('accepts %s as %i seconds', async (header, expected) => {
        await expect(retryAfterFor(header)).resolves.toBe(expected);
      });

      it.each([
        ['0', 1],
        ['31', 30],
        ['45', 30],
        ['86400', 30],
        ['99999999999999999999', 30],
      ])('clamps %s to %i', async (header, expected) => {
        await expect(retryAfterFor(header)).resolves.toBe(expected);
      });

      it('accepts whole seconds with surrounding whitespace', async () => {
        await expect(retryAfterFor(' 5 ')).resolves.toBe(5);
      });

      it.each([
        ['an HTTP date', 'Wed, 25 Nov 2026 07:28:00 GMT'],
        ['a negative number', '-1'],
        ['a decimal', '5.5'],
        ['exponent notation', '1e3'],
        ['trailing junk', '5abc'],
        ['a word', 'soon'],
        ['an empty value', ''],
        ['only whitespace', '   '],
      ])('falls back to 2 for %s', async (_, header) => {
        await expect(retryAfterFor(header)).resolves.toBe(2);
      });

      it.each([
        ['an HTTP date', 'Wed, 25 Nov 2026 07:28:00 GMT'],
        ['trailing junk', '5abc'],
        ['a valid value', '5'],
        ['an out-of-range value', '86400'],
      ])(
        'always gives a whole number from 1 to 30 for %s',
        async (_, header) => {
          const seconds = await retryAfterFor(header);

          expect(Number.isInteger(seconds)).toBe(true);
          expect(seconds).toBeGreaterThanOrEqual(1);
          expect(seconds).toBeLessThanOrEqual(30);
        },
      );
    });

    it('logs a warning on 429', async () => {
      respondWithJSON({ status_code: 25, success: false }, 429);

      await rejectionOf(service.searchTitle('Home Alone'));

      expect(warn).toHaveBeenCalled();
    });
  });

  describe('searchTitle (RMSTR-56)', () => {
    const QUERY = 'Home Alone';
    const people = multiSearch.results.filter((r) => r.media_type === 'person');
    const works = multiSearch.results.filter(
      (r) => r.media_type === 'movie' || r.media_type === 'tv',
    );

    describe('request', () => {
      const requestedURL = (): URL => {
        const [url] = (global.fetch as jest.Mock).mock.calls[0] as [string];
        return new URL(url);
      };

      it('calls /search/multi with the bearer token and a timeout', async () => {
        respondWithJSON(multiSearch);

        await service.searchTitle(QUERY);

        expect(global.fetch).toHaveBeenCalledTimes(1);
        const [url, init] = (global.fetch as jest.Mock).mock.calls[0] as [
          string,
          RequestInit,
        ];
        expect(url.startsWith(`${BASE_URL}/search/multi?`)).toBe(true);
        expect(init.method).toBe('GET');
        expect(init.headers).toEqual({ Authorization: `Bearer ${TOKEN}` });
        expect(init.signal).toBeInstanceOf(AbortSignal);
      });

      it('sends the search text as the query and excludes adult titles', async () => {
        respondWithJSON(multiSearch);

        await service.searchTitle(QUERY);

        const url = requestedURL();
        expect(url.searchParams.get('query')).toBe(QUERY);
        expect(url.searchParams.get('include_adult')).toBe('false');
      });

      it.each([['AC/DC'], ['Fast & Furious'], ['Amélie'], ['50% Off?#']])(
        'encodes %s so it arrives at TMDB unchanged',
        async (query) => {
          respondWithJSON({ ...multiSearch, results: [] });

          await service.searchTitle(query);

          const url = requestedURL();
          expect(url.pathname).toBe('/3/search/multi');
          expect(url.searchParams.get('query')).toBe(query);
        },
      );

      it('sends nothing but the search text from the caller', async () => {
        respondWithJSON(multiSearch);

        await service.searchTitle(QUERY);

        const params = [...requestedURL().searchParams.keys()].sort();
        expect(params).toEqual(
          ['include_adult', 'language', 'page', 'query'].sort(),
        );
      });
    });

    describe('mapping', () => {
      it('maps a TV result using name and first_air_date', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        expect(results).toContainEqual(
          expect.objectContaining({
            tmdbId: '65282',
            kind: 'tv',
            name: 'Home Alone',
            year: 2013,
            posterURL:
              'https://image.tmdb.org/t/p/w500/1hqGagr94soBq70Lq7tPHvNmmxy.jpg',
          }),
        );
      });

      it('maps a movie result using title and release_date', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        expect(results).toContainEqual(
          expect.objectContaining({
            tmdbId: '772',
            kind: 'movie',
            name: 'Home Alone 2: Lost in New York',
            year: 1992,
            posterURL:
              'https://image.tmdb.org/t/p/w500/uuitWHpJwxD1wruFl2nZHIb4UGN.jpg',
          }),
        );
      });

      it('returns every movie and TV result, in TMDB order', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        expect(results.map((r) => r.tmdbId)).toEqual(
          works.map((r) => `${r.id}`),
        );
      });

      it('leaves people out', async () => {
        expect(people.length).toBeGreaterThan(0);
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        const ids = results.map((r) => r.tmdbId);
        for (const person of people) expect(ids).not.toContain(`${person.id}`);
      });

      it('returns TMDB IDs as strings', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        for (const result of results)
          expect(typeof result.tmdbId).toBe('string');
      });

      // Upcoming titles often have an empty release_date. They stay in the
      // results with no year, as `year` is "integer or absent" in the schema.
      it('keeps a result with an empty release_date and leaves year out', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        const upcoming = results.find((r) => r.tmdbId === '1832995');
        expect(upcoming).toBeDefined();
        expect(upcoming?.name).toBe('Untitled Home Alone Film');
        expect(upcoming?.year).toBeUndefined();
      });

      it('leaves posterURL undefined when poster_path is null', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        const noPoster = results.find((r) => r.tmdbId === '95448');
        expect(noPoster).toBeDefined();
        expect(noPoster?.posterURL).toBeUndefined();
      });

      // Same shape as the nested `title` in edition-schema.md, so the client
      // can decode it into the same Title type.
      it('serializes to the nested title shape, with no imdbId or internal fields', async () => {
        respondWithJSON(multiSearch);

        const results = await service.searchTitle(QUERY);

        const wire = JSON.parse(JSON.stringify(results)) as Record<
          string,
          unknown
        >[];
        const allowed = ['tmdbId', 'kind', 'name', 'year', 'posterURL'];
        for (const result of wire) {
          for (const key of Object.keys(result)) expect(allowed).toContain(key);
          expect(result).not.toHaveProperty('imdbId');
          expect(result).not.toHaveProperty('posterPath');
          expect(result).not.toHaveProperty('raw');
        }
      });

      it('returns an empty list when TMDB has no results', async () => {
        respondWithJSON({ ...multiSearch, results: [] });

        await expect(service.searchTitle(QUERY)).resolves.toEqual([]);
      });
    });

    describe('skipped entries', () => {
      const [movie] = works.filter((r) => r.media_type === 'movie');
      const [tv] = works.filter((r) => r.media_type === 'tv');

      it.each([
        ['null', null],
        ['a string', 'Home Alone'],
        ['missing id', { ...movie, id: undefined }],
        ['a non-numeric id', { ...movie, id: 'abc' }],
        ['an unknown media_type', { ...movie, media_type: 'collection' }],
        ['no media_type', { ...movie, media_type: undefined }],
        ['a movie with no title', { ...movie, title: undefined }],
        ['a TV show with no name', { ...tv, name: undefined }],
      ])('skips an entry that is %s and keeps the rest', async (_, entry) => {
        respondWithJSON({ ...multiSearch, results: [entry, tv] });

        const results = await service.searchTitle(QUERY);

        expect(results.map((r) => r.tmdbId)).toEqual([`${tv.id}`]);
      });
    });

    describe('upstream failure', () => {
      it('throws GatewayTimeout when the request times out', async () => {
        global.fetch = jest
          .fn()
          .mockRejectedValueOnce(
            new DOMException(
              'The operation was aborted due to timeout',
              'TimeoutError',
            ),
          );

        await expect(service.searchTitle(QUERY)).rejects.toThrow(
          GatewayTimeoutException,
        );
      });

      it('throws BadGateway on a network error', async () => {
        global.fetch = jest.fn().mockRejectedValueOnce(
          new TypeError('fetch failed', {
            cause: { code: 'ECONNREFUSED' },
          }),
        );

        await expect(service.searchTitle(QUERY)).rejects.toThrow(
          BadGatewayException,
        );
      });

      it.each([[401], [404], [500], [503]])(
        'throws BadGateway when TMDB responds with %i',
        async (status) => {
          respondWithJSON({ status_code: 7, success: false }, status);

          await expect(service.searchTitle(QUERY)).rejects.toThrow(
            BadGatewayException,
          );
        },
      );

      it('throws BadGateway when the body is not JSON', async () => {
        respondWithBody('<html><body>Home Alone</body></html>');

        await expect(service.searchTitle(QUERY)).rejects.toThrow(
          BadGatewayException,
        );
      });

      it.each([
        ['an array', []],
        ['a string', 'Home Alone'],
        ['null', null],
      ])('throws BadGateway when the JSON is %s', async (_, json) => {
        respondWithJSON(json);

        await expect(service.searchTitle(QUERY)).rejects.toThrow(
          BadGatewayException,
        );
      });

      it.each([
        ['missing', undefined],
        ['an object', {}],
        ['a string', 'Home Alone'],
      ])(
        'throws BadGateway, not an empty list, when results is %s',
        async (_, results) => {
          respondWithJSON({ ...multiSearch, results });

          await expect(service.searchTitle(QUERY)).rejects.toThrow(
            BadGatewayException,
          );
        },
      );
    });

    describe('privacy', () => {
      const QUERY_TEXT = 'Zzyzx Road';

      const outcomes: [string, () => void][] = [
        ['a result list', () => respondWithJSON(multiSearch)],
        ['a non-2xx response', () => respondWithJSON({}, 500)],
        ['a 429', () => respondWithJSON({}, 429)],
        ['a body that is not JSON', () => respondWithBody('{"results": ')],
        [
          'a missing results list',
          () => respondWithJSON({ page: 1, results: undefined }),
        ],
        [
          'a network error',
          () => {
            global.fetch = jest.fn().mockRejectedValueOnce(
              new TypeError('fetch failed', {
                cause: { code: 'ENOTFOUND' },
              }),
            );
          },
        ],
        [
          'a timeout',
          () => {
            global.fetch = jest
              .fn()
              .mockRejectedValueOnce(
                new DOMException(
                  'The operation was aborted due to timeout',
                  'TimeoutError',
                ),
              );
          },
        ],
      ];

      it.each(outcomes)(
        'does not log the search text on %s',
        async (_, arrange) => {
          arrange();
          const log = jest.spyOn(Logger.prototype, 'log').mockImplementation();

          await service.searchTitle(QUERY_TEXT).catch(() => undefined);

          const logged = [
            loggedText(),
            ...(log.mock.calls as unknown[][]).flat().map(String),
          ].join('\n');
          expect(logged).not.toContain(QUERY_TEXT);
          expect(logged).not.toContain(encodeURIComponent(QUERY_TEXT));
        },
      );
    });
  });

  describe('getTVDetails (RMSTR-82)', () => {
    const SHOW_ID = 85271;

    describe('request', () => {
      it('calls /tv/{id} with the bearer token and a timeout', async () => {
        respondWithJSON(wandaVisionDetails);

        await service.getTVDetails(SHOW_ID);

        expect(global.fetch).toHaveBeenCalledTimes(1);
        const [url, init] = (global.fetch as jest.Mock).mock.calls[0] as [
          string,
          RequestInit,
        ];
        expect(url).toBe(`${BASE_URL}/tv/${SHOW_ID}`);
        expect(init.method).toBe('GET');
        expect(init.headers).toEqual({ Authorization: `Bearer ${TOKEN}` });
        expect(init.signal).toBeInstanceOf(AbortSignal);
      });

      it('sends no query parameters', async () => {
        respondWithJSON(wandaVisionDetails);

        await service.getTVDetails(SHOW_ID);

        const [url] = (global.fetch as jest.Mock).mock.calls[0] as [string];
        expect(new URL(url).search).toBe('');
      });
    });

    describe('mapping', () => {
      it('maps the recorded WandaVision response', async () => {
        respondWithJSON(wandaVisionDetails);

        await expect(service.getTVDetails(SHOW_ID)).resolves.toEqual({
          tmdbId: '85271',
          kind: 'tv',
          seasonCount: 1,
        });
      });

      // The recorded response lists specials as season 0 next to season 1;
      // number_of_seasons leaves them out, and so must seasonCount.
      it('does not count specials (season 0)', async () => {
        const seasonNumbers = wandaVisionDetails.seasons.map(
          (season) => season.season_number,
        );
        expect(seasonNumbers).toContain(0);
        respondWithJSON(wandaVisionDetails);

        const details = await service.getTVDetails(SHOW_ID);

        expect(details.seasonCount).toBe(
          seasonNumbers.filter((n) => n > 0).length,
        );
      });

      it('uses number_of_seasons rather than counting the seasons list', async () => {
        respondWithJSON({ ...wandaVisionDetails, number_of_seasons: 9 });

        const details = await service.getTVDetails(SHOW_ID);

        expect(details.seasonCount).toBe(9);
      });

      it('returns the TMDB ID as a string', async () => {
        respondWithJSON(wandaVisionDetails);

        const details = await service.getTVDetails(SHOW_ID);

        expect(typeof details.tmdbId).toBe('string');
      });

      it("takes the ID from TMDB's response", async () => {
        respondWithJSON({ ...wandaVisionDetails, id: 1399 });

        const details = await service.getTVDetails(SHOW_ID);

        expect(details.tmdbId).toBe('1399');
      });

      it.each([
        ['missing', undefined],
        ['a string', '85271'],
        ['an object', {}],
        ['null', null],
      ])(
        "falls back to the requested ID when TMDB's id is %s",
        async (_, id) => {
          respondWithJSON({ ...wandaVisionDetails, id });

          const details = await service.getTVDetails(SHOW_ID);

          expect(details.tmdbId).toBe(`${SHOW_ID}`);
        },
      );
    });

    describe('no season data', () => {
      it.each([
        ['missing', undefined],
        ['0', 0],
        ['a string', '3'],
        ['null', null],
      ])(
        'leaves seasonCount out when number_of_seasons is %s',
        async (_, numberOfSeasons) => {
          respondWithJSON({
            ...wandaVisionDetails,
            number_of_seasons: numberOfSeasons,
          });

          const details = await service.getTVDetails(SHOW_ID);

          expect(details.seasonCount).toBeUndefined();
          expect(details).toMatchObject({ tmdbId: '85271', kind: 'tv' });
        },
      );

      it('serializes with no seasonCount key, never 0', async () => {
        respondWithJSON({ ...wandaVisionDetails, number_of_seasons: 0 });

        const details = await service.getTVDetails(SHOW_ID);

        expect(JSON.parse(JSON.stringify(details))).toEqual({
          tmdbId: '85271',
          kind: 'tv',
        });
      });

      it('still returns the show when the body is an empty object', async () => {
        respondWithJSON({});

        await expect(service.getTVDetails(SHOW_ID)).resolves.toEqual({
          tmdbId: `${SHOW_ID}`,
          kind: 'tv',
          seasonCount: undefined,
        });
      });
    });

    describe('unknown show', () => {
      it('throws NotFound when TMDB responds with 404', async () => {
        respondWithJSON(
          {
            success: false,
            status_code: 34,
            status_message: 'The resource you requested could not be found.',
          },
          404,
        );

        await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
          NotFoundException,
        );
      });

      it('logs nothing on a 404', async () => {
        respondWithJSON({ success: false, status_code: 34 }, 404);

        await rejectionOf(service.getTVDetails(SHOW_ID));

        expect(warn).not.toHaveBeenCalled();
        expect(error).not.toHaveBeenCalled();
      });

      // The 404 belongs to the TV details call only. A 404 from /find must
      // stay a 502, or /upc would report a disc UPCMDB knows as not found.
      it.each([
        ['getTitle', (s: TmdbService) => s.getTitle(ZOOTOPIA_IMDB, 'movie')],
        ['searchTitle', (s: TmdbService) => s.searchTitle('Home Alone')],
      ])(
        '%s still throws BadGateway, not NotFound, on a TMDB 404 with a JSON body',
        async (_, call) => {
          respondWithJSON({ success: false, status_code: 34 }, 404);

          await expect(call(service)).rejects.toThrow(BadGatewayException);
        },
      );
    });

    describe('upstream failure', () => {
      it('throws GatewayTimeout when the request times out', async () => {
        global.fetch = jest
          .fn()
          .mockRejectedValueOnce(
            new DOMException(
              'The operation was aborted due to timeout',
              'TimeoutError',
            ),
          );

        await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
          GatewayTimeoutException,
        );
      });

      it('throws BadGateway on a network error', async () => {
        global.fetch = jest.fn().mockRejectedValueOnce(
          new TypeError('fetch failed', {
            cause: { code: 'ECONNREFUSED' },
          }),
        );

        await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
          BadGatewayException,
        );
      });

      it.each([[401], [500], [503]])(
        'throws BadGateway when TMDB responds with %i',
        async (status) => {
          respondWithJSON({ status_code: 7, success: false }, status);

          await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
            BadGatewayException,
          );
        },
      );

      it('throws BadGateway when the body is not JSON', async () => {
        respondWithBody('<html><body>WandaVision</body></html>');

        await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
          BadGatewayException,
        );
      });

      it.each([
        ['an array', []],
        ['a string', 'WandaVision'],
        ['a number', 42],
        ['null', null],
      ])('throws BadGateway when the JSON is %s', async (_, json) => {
        respondWithJSON(json);

        await expect(service.getTVDetails(SHOW_ID)).rejects.toThrow(
          BadGatewayException,
        );
      });
    });

    describe('privacy', () => {
      // An ID that appears nowhere else in the responses or log messages.
      const PRIVATE_ID = 987654321;

      const outcomes: [string, () => void][] = [
        [
          'a show',
          () => respondWithJSON({ ...wandaVisionDetails, id: undefined }),
        ],
        ['a show with no season data', () => respondWithJSON({})],
        ['a 404', () => respondWithJSON({ status_code: 34 }, 404)],
        ['a non-2xx response', () => respondWithJSON({}, 500)],
        ['a 429', () => respondWithJSON({}, 429)],
        ['a body that is not JSON', () => respondWithBody('{"id": ')],
        ['JSON that is not an object', () => respondWithJSON([])],
        [
          'a network error',
          () => {
            global.fetch = jest.fn().mockRejectedValueOnce(
              new TypeError('fetch failed', {
                cause: { code: 'ENOTFOUND' },
              }),
            );
          },
        ],
        [
          'a timeout',
          () => {
            global.fetch = jest
              .fn()
              .mockRejectedValueOnce(
                new DOMException(
                  'The operation was aborted due to timeout',
                  'TimeoutError',
                ),
              );
          },
        ],
      ];

      it.each(outcomes)(
        'does not log the show ID on %s',
        async (_, arrange) => {
          arrange();
          const log = jest.spyOn(Logger.prototype, 'log').mockImplementation();

          await service.getTVDetails(PRIVATE_ID).catch(() => undefined);

          const logged = [
            loggedText(),
            ...(log.mock.calls as unknown[][]).flat().map(String),
          ].join('\n');
          expect(logged).not.toContain(`${PRIVATE_ID}`);
        },
      );
    });
  });

  describe('getPosterURL', () => {
    const posterPath = tmdbMovie.movie_results[0].poster_path;

    it.each(Object.values(PosterSize))(
      'builds the TMDB image URL for size %s',
      (size) => {
        expect(service.getPosterURL(posterPath, size)).toBe(
          `https://image.tmdb.org/t/p/${size}/oJ7g2CifqpStmoYQyaLQgEU32qO.jpg`,
        );
      },
    );

    it('covers exactly the poster sizes TMDB offers', () => {
      expect(Object.values(PosterSize)).toEqual([
        'w92',
        'w154',
        'w185',
        'w342',
        'w500',
        'w780',
        'original',
      ]);
    });

    it.each(Object.values(PosterSize))(
      'produces a URL that parses, with no doubled slash (size %s)',
      (size) => {
        const url = new URL(service.getPosterURL(posterPath, size));

        expect(url.protocol).toBe('https:');
        expect(url.pathname).not.toContain('//');
        expect(url.pathname.endsWith(posterPath)).toBe(true);
      },
    );

    it('makes no network request', () => {
      global.fetch = jest.fn();

      service.getPosterURL(posterPath, PosterSize.W500);

      expect(global.fetch).not.toHaveBeenCalled();
    });
  });

  describe('privacy', () => {
    const failures: [string, () => void][] = [
      ['a non-2xx response', () => respondWithJSON({}, 500)],
      [
        'a body that is not JSON',
        () => respondWithBody('{"title": "Zootopia 2", '),
      ],
      ['JSON that is not an object', () => respondWithJSON(['Zootopia 2'])],
      [
        'missing result lists',
        () => respondWithJSON({ movie_results: 'Zootopia 2' }),
      ],
      [
        'a network error',
        () => {
          global.fetch = jest.fn().mockRejectedValueOnce(
            new TypeError('fetch failed', {
              cause: { code: 'ENOTFOUND' },
            }),
          );
        },
      ],
    ];

    it.each(failures)(
      'does not log the IMDb ID or title on %s',
      async (_, arrange) => {
        arrange();

        await expect(service.getTitle(ZOOTOPIA_IMDB, 'movie')).rejects.toThrow(
          BadGatewayException,
        );

        const logged = loggedText();
        expect(logged).not.toContain(ZOOTOPIA_IMDB);
        expect(logged).not.toContain('Zootopia');
      },
    );

    it('does not log the IMDb ID or title on a kind mismatch', async () => {
      respondWithJSON(tmdbMovie);

      await service.getTitle(ZOOTOPIA_IMDB, 'tv');

      const logged = loggedText();
      expect(logged).not.toContain(ZOOTOPIA_IMDB);
      expect(logged).not.toContain('Zootopia');
    });
  });
});
