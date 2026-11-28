/**
 * Cache and counter storage. Keys are sanitized hashes only: no question text,
 * device ID or location is ever used as a storage key.
 */

export interface KVLike {
  get(key: string, type: 'json'): Promise<unknown>;
  put(key: string, value: string, options?: { expirationTtl?: number }): Promise<void>;
}

export interface CacheApiLike {
  match(request: Request): Promise<Response | undefined>;
  put(request: Request, response: Response): Promise<boolean | void>;
}

export interface StoreDeps {
  /** Stored as JSON; KV is preferred when bound. */
  kv?: KVLike;
  /** Test seam and fallback for Workers' `caches.default`. */
  cacheApi?: CacheApiLike;
  now?: () => Date;
}

const CACHE_ORIGIN = 'https://noor-ai-cache.invalid';

const toHex = (buffer: ArrayBuffer): string =>
  Array.from(new Uint8Array(buffer), (byte) => byte.toString(16).padStart(2, '0')).join('');

/** SHA-256 when Web Crypto exists (Workers and modern Node); deterministic fallback otherwise. */
export async function hashKey(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const subtle = (globalThis as { crypto?: { subtle?: SubtleCrypto } }).crypto?.subtle;
  if (subtle) {
    return toHex(await subtle.digest('SHA-256', bytes));
  }
  let a = 0x811c9dc5;
  let b = 0x01000193;
  for (const byte of bytes) {
    a = Math.imul(a ^ byte, 0x01000193) >>> 0;
    b = Math.imul(b ^ byte, 0x85ebca6b) >>> 0;
  }
  return `${a.toString(16).padStart(8, '0')}${b.toString(16).padStart(8, '0')}`;
}

function cacheRequest(key: string): Request {
  return new Request(`${CACHE_ORIGIN}/${encodeURIComponent(key)}`);
}

function resolveCacheApi(deps: StoreDeps): CacheApiLike | undefined {
  if (deps.cacheApi) return deps.cacheApi;
  const globalCaches = (globalThis as { caches?: { default?: CacheApiLike } }).caches;
  return globalCaches?.default;
}

export interface JsonCache {
  get<T>(key: string): Promise<T | null>;
  put(key: string, value: unknown, ttlSeconds: number): Promise<void>;
}

export function createJsonCache(deps: StoreDeps): JsonCache {
  const cacheApi = deps.kv ? undefined : resolveCacheApi(deps);
  return {
    async get<T>(key: string): Promise<T | null> {
      if (deps.kv) return (await deps.kv.get(key, 'json') as T | null) ?? null;
      if (!cacheApi) return null;
      const cached = await cacheApi.match(cacheRequest(key));
      if (!cached?.ok) return null;
      try {
        return await cached.json() as T;
      } catch {
        return null;
      }
    },
    async put(key: string, value: unknown, ttlSeconds: number): Promise<void> {
      const serialized = JSON.stringify(value);
      if (deps.kv) {
        await deps.kv.put(key, serialized, { expirationTtl: ttlSeconds });
        return;
      }
      if (!cacheApi) return;
      await cacheApi.put(cacheRequest(key), new Response(serialized, {
        headers: {
          'content-type': 'application/json',
          'cache-control': `public, max-age=${ttlSeconds}`,
        },
      }));
    },
  };
}

export interface CounterStore {
  /** Returns the new count after incrementing. */
  increment(key: string, ttlSeconds: number): Promise<number>;
}

export function createCounterStore(deps: StoreDeps): CounterStore {
  const cache = createJsonCache(deps);
  const now = deps.now ?? (() => new Date());
  return {
    async increment(key: string, ttlSeconds: number): Promise<number> {
      // Cache API counters are best-effort; a KV binding gives durable counters.
      // Neither path stores user text, only a hashed key and a number.
      const previous = await cache.get<{ count: number; resetAt: number }>(key);
      const timestamp = now().getTime();
      const current = previous && previous.resetAt > timestamp
        ? { count: previous.count + 1, resetAt: previous.resetAt }
        : { count: 1, resetAt: timestamp + ttlSeconds * 1000 };
      await cache.put(key, current, ttlSeconds);
      return current.count;
    },
  };
}
