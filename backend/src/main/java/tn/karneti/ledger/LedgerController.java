package tn.karneti.ledger;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;
import tn.karneti.common.Money;

@RestController
@RequestMapping("/api/v1")
public class LedgerController {

    public record CreditRequest(@NotNull UUID operationId, @NotNull Money amount, @Size(max = 1000) String note,
                                UUID voiceId, @NotNull Instant occurredAt) {}

    public record PaymentRequest(@NotNull UUID operationId, @NotNull Money amount, @Size(max = 1000) String note,
                                 @NotNull Instant occurredAt) {}

    public record ReversalRequest(@NotNull UUID operationId, @NotNull @Size(max = 300) String reason,
                                  @NotNull Instant occurredAt) {}

    private final LedgerService ledger;
    private final StatementService statements;

    public LedgerController(LedgerService ledger, StatementService statements) {
        this.ledger = ledger;
        this.statements = statements;
    }

    /** Structured statement (the app renders the PDF); optional period on occurred_at, inclusive. */
    @GetMapping("/customers/{customerId}/statement")
    StatementService.Statement statement(@PathVariable UUID customerId, @RequestParam(required = false) Instant from,
                                         @RequestParam(required = false) Instant to) {
        return statements.statement(CurrentUser.get().businessId(), customerId, from, to);
    }

    @GetMapping("/ledger/{entryId}/receipt")
    StatementService.Receipt receipt(@PathVariable UUID entryId) {
        return statements.receipt(CurrentUser.get().businessId(), entryId);
    }

    @PostMapping("/customers/{customerId}/credits")
    ResponseEntity<LedgerService.Result> credit(@PathVariable UUID customerId, @Valid @RequestBody CreditRequest r,
                                                @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        CurrentUser u = CurrentUser.get();
        return ResponseEntity.status(201).body(ledger.credit(u.businessId(), u.userId(), customerId, r.operationId(),
                r.amount(), r.note(), r.voiceId(), r.occurredAt(), deviceId));
    }

    @PostMapping("/customers/{customerId}/payments")
    ResponseEntity<LedgerService.Result> payment(@PathVariable UUID customerId, @Valid @RequestBody PaymentRequest r,
                                                 @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        CurrentUser u = CurrentUser.get();
        return ResponseEntity.status(201).body(ledger.payment(u.businessId(), u.userId(), customerId, r.operationId(),
                r.amount(), r.note(), r.occurredAt(), deviceId));
    }

    @PostMapping("/entries/{entryId}/reversal")
    ResponseEntity<LedgerService.Result> reverse(@PathVariable UUID entryId, @Valid @RequestBody ReversalRequest r,
                                                 @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        CurrentUser u = CurrentUser.get();
        return ResponseEntity.status(201).body(ledger.reverse(u.businessId(), u.userId(), entryId, r.operationId(),
                r.reason(), r.occurredAt(), deviceId));
    }

    @GetMapping("/customers/{customerId}/entries")
    LedgerService.Page history(@PathVariable UUID customerId, @RequestParam(required = false) String cursor,
                               @RequestParam(defaultValue = "50") int limit) {
        return ledger.history(CurrentUser.get().businessId(), customerId, cursor, limit);
    }

    @GetMapping("/entries/{entryId}")
    LedgerService.Entry entry(@PathVariable UUID entryId) {
        return ledger.get(CurrentUser.get().businessId(), entryId);
    }
}
