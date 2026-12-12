package tn.karneti.auth;

import java.time.Clock;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;
import tn.karneti.common.ApiException;

/**
 * Fixed-window limiter keyed by action + client key.
 * shortcut: in-memory, one backend instance only; move to a PostgreSQL table if we scale out.
 */
@Component
public class RateLimiter {

    private record Window(long start, int count) {}

    private final ConcurrentHashMap<String, Window> windows = new ConcurrentHashMap<>();
    private final Clock clock;

    public RateLimiter(Clock clock) {
        this.clock = clock;
    }

    public void check(String key, int max, long windowSeconds) {
        long now = clock.millis();
        Window w = windows.compute(key, (k, old) ->
                old == null || now - old.start >= windowSeconds * 1000 ? new Window(now, 1) : new Window(old.start, old.count + 1));
        if (w.count > max) {
            throw new ApiException(429, "RATE_LIMITED", "Too many attempts, try again later");
        }
        if (windows.size() > 50_000) windows.clear(); // bound memory under abuse
    }
}
