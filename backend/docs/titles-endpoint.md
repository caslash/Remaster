# TV show details endpoint (client contract)

How a client gets a TV show's season count (RMSTR-82). The season picker (RMSTR-79) is built against this document: it offers seasons 1 to `seasonCount`, rather than an open-ended grid.

Implementation: [`src/tmdb/tmdb.controller.ts`](../src/tmdb/tmdb.controller.ts), [`src/tmdb/tmdb.module.ts`](../src/tmdb/tmdb.module.ts) (the cache), [`src/tmdb/tmdb.service.ts`](../src/tmdb/tmdb.service.ts), [`src/tmdb/types/tvdetails.ts`](../src/tmdb/types/tvdetails.ts), [`src/common/pipes/positive-int.pipe.ts`](../src/common/pipes/positive-int.pipe.ts), and for the 503, [`src/common/filters/retry-after.filter.ts`](../src/common/filters/retry-after.filter.ts). If this document and the code disagree, fix whichever is wrong in the same change.

## Request

`GET /titles/tv/{tmdbId}`

| Part     | Required | Values                | Notes                                                                                         |
| -------- | -------- | --------------------- | --------------------------------------------------------------------------------------------- |
| `tmdbId` | yes      | a positive integer    | The show's TMDB ID, the `tmdbId` of a title whose `kind` is `tv` (from `/upc` or `/search`). |

The ID must be digits only and greater than 0. Anything else (`abc`, `1.5`, `1e3`, `0`, `-1`, `-0`, an encoded path such as `..%2F`) is rejected with a 400 **before TMDB is called**. Leading zeros are accepted and dropped (`007` is show 7); clients should send the ID exactly as they received it.

There's only a TV route. TMDB IDs are unique per kind, so a movie's ID would name a different show (or none); clients should call this only for titles whose `kind` is `tv`. `/titles/movie/…` isn't a route and gets Nest's default 404.

### What TMDB receives

On a cache miss (see [Caching](#caching)), the server calls TMDB's [TV series details](https://developer.themoviedb.org/reference/tv-series-details) once: `GET {TMDB_BASE_URL}/tv/{tmdbId}` with the server's bearer token and a 5-second timeout. Nothing else from the client is sent.

### Caching

Successful responses are kept **in memory** for **24 hours**, so repeat requests for a show are answered without calling TMDB (decided 2026-12-14, RMSTR-82):

- **Key:** the request path, `/titles/tv/{tmdbId}`. One entry per show, never per client.
- **What's cached:** only a 200, including one with no `seasonCount`. A 400, 404, 502, 503 or 504 is never cached, so the next request tries TMDB again.
- **How long:** 24 hours from when the entry was stored. A show that gains a season on TMDB has the new count within a day.
- **How many:** at most 3000 shows. When it's full, the least recently used show is dropped.
- **Where:** in the server process only. Nothing is written to the database, a redeploy empties the cache, and each running instance keeps its own.

Only this route is cached; `/search` and `/upc` aren't affected. Clients get no caching headers and shouldn't assume a response is fresh or stale.

## Responses

### 200 OK

A JSON object:

| Field         | Type                     | Notes                                                                                                                                                         |
| ------------- | ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `tmdbId`      | string, always present   | TMDB's numeric ID as a string, as everywhere else in the API. Taken from TMDB's response; the requested ID is used if TMDB's `id` is missing or not a number. |
| `kind`        | `tv`, always present     | Always `tv`.                                                                                                                                                  |
| `seasonCount` | integer ≥ 1, or absent   | TMDB's `number_of_seasons`. See below.                                                                                                                        |

How `seasonCount` is worked out:

- It's TMDB's `number_of_seasons`, which **doesn't count specials**. TMDB lists specials as season 0 in the show's `seasons` list, but leaves them out of `number_of_seasons`. The recorded WandaVision response ([`src/tmdb/mock/wandavision.json`](../src/tmdb/mock/wandavision.json)) has `number_of_seasons: 1` with seasons 0 and 1 listed.
- It's whatever TMDB counts, so it may include a season TMDB has announced but that hasn't aired yet.
- It's **absent** (never 0) when TMDB's response has no `number_of_seasons`, has one that isn't a number, or has 0. The response is still 200. Clients should treat an absent count as "unknown" and fall back to a default grid. The iOS app offers seasons 1 to 12 with Show more.

Example (`GET /titles/tv/85271`):

```json
{
  "tmdbId": "85271",
  "kind": "tv",
  "seasonCount": 1
}
```

With no season data:

```json
{
  "tmdbId": "85271",
  "kind": "tv"
}
```

### Errors

Error bodies use Nest's default shape: a JSON object with `statusCode`, `message` and `error`. **Clients should branch on the status code only**, not on the message text.

| Status                      | When                                                                                                                                                  | Calls TMDB? |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| **400 Bad Request**         | `tmdbId` isn't a positive integer (see [Request](#request)).                                                                                          | no          |
| **404 Not Found**           | TMDB answered 404: it has no TV show with that ID.                                                                                                    | yes         |
| **502 Bad Gateway**         | TMDB returned an error status other than 404 or 429, the request failed (e.g. a network error), or the response isn't JSON or isn't a JSON object.   | yes         |
| **503 Service Unavailable** | TMDB rate-limited the server (429). Has a `Retry-After` header.                                                                                       | yes         |
| **504 Gateway Timeout**     | TMDB didn't respond, or didn't finish sending the body, within 5 seconds.                                                                             | yes         |

The 404 applies to this endpoint only. A TMDB 404 during `/find` (the `/upc` lookup) or `/search/multi` (title search) is still a 502 inside the server, so `/upc` keeps returning a partial match and `/search` keeps its documented errors.

The 503's `Retry-After` follows the same rules as title search: a whole number of seconds from 1 to 30, with TMDB's value clamped into that range and `2` when TMDB's value is missing or unusable. See [Retry-After on a 503](search-endpoint.md#retry-after-on-a-503).

#### What the client should do

- **400:** a bug in the client; don't retry. Only send IDs from a `tv` title.
- **404:** TMDB doesn't know the show (e.g. it was removed or merged). Fall back to the default grid (iOS: seasons 1 to 12 with Show more).
- **503:** wait `Retry-After` seconds, then retry once at most. If that fails too, fall back to the default grid.
- **502, 504:** a temporary failure. Fall back to the default grid; the picker shouldn't block on this request.
- **200 with no `seasonCount`:** fall back to the default grid.

## Privacy

- **Sent by the client:** one TMDB show ID per request. No library contents, no seasons owned, no user or device identifier.
- **Sent to TMDB:** the show ID and the server's token. Nothing else from the client.
- **Stored:** each show's response, in the server's memory, for up to 24 hours, keyed by the show ID alone (see [Caching](#caching)). Nothing about the client is stored with it, and nothing is written to the database.
- **Logged on every request:** one timing line from `TimingInterceptor` with the handler name (`TmdbController.getTVShow`) and the duration. It's built from the controller and handler names, so it never contains the ID, path, IP or headers.
- **Logged on failure:** TMDB's status (and status text for errors other than 404 and 429), network error codes, the timeout message, the length of an unreadable body, and a note when the body isn't a JSON object. **The show ID is never logged** by the application. A 404 and a 400 log nothing beyond the timing line.
- **Not correlated:** the server keeps no per-client state, so requests can't be linked to each other. The cache records which shows were asked for recently, but not by whom, and it isn't logged.
- **Known gap (RMSTR-10):** the ID is part of the URL path (`/titles/tv/{tmdbId}`), so hosting-level request logs on Railway could record it next to the client's IP, regardless of what the application logs. Whether those logs can be turned off is RMSTR-10.
