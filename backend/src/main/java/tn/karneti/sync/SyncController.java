package tn.karneti.sync;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;

@RestController
@RequestMapping("/api/v1/sync")
public class SyncController {

    public record PushRequest(@NotNull @Size(max = 100) List<SyncService.Op> operations) {}

    public record PushResponse(List<SyncService.OpResult> results) {}

    private final SyncService sync;

    public SyncController(SyncService sync) {
        this.sync = sync;
    }

    @PostMapping("/bootstrap")
    SyncService.Snapshot bootstrap() {
        CurrentUser u = CurrentUser.get();
        return sync.bootstrap(u.businessId(), u.userId());
    }

    /** 200 with one result per operation, in order; APPLIED / REJECTED (with code) / RETRY. */
    @PostMapping("/push")
    PushResponse push(@Valid @RequestBody PushRequest r,
                      @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        CurrentUser u = CurrentUser.get();
        return new PushResponse(sync.push(u.businessId(), u.userId(), deviceId, r.operations()));
    }

    @GetMapping("/pull")
    SyncService.Changes pull(@RequestParam(required = false) String cursor,
                             @RequestParam(defaultValue = "200") int limit) {
        CurrentUser u = CurrentUser.get();
        return sync.pull(u.businessId(), u.userId(), cursor, limit);
    }
}
