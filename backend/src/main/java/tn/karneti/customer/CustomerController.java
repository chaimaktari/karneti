package tn.karneti.customer;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;
import tn.karneti.common.ApiException;

@RestController
@RequestMapping("/api/v1/customers")
public class CustomerController {

    public record CreateRequest(@NotNull UUID id, @NotNull String name, String phone, String note) {}

    private final CustomerService service;

    public CustomerController(CustomerService service) {
        this.service = service;
    }

    @GetMapping
    CustomerService.Page list(@RequestParam(required = false) String q, @RequestParam(required = false) String cursor,
                              @RequestParam(defaultValue = "50") int limit) {
        if (q != null && q.length() > 80) throw new ApiException(400, "VALIDATION_FAILED", "Query too long");
        return service.list(CurrentUser.get().businessId(), q, cursor, limit);
    }

    @PostMapping
    ResponseEntity<CustomerService.CustomerDto> create(@Valid @RequestBody CreateRequest r) {
        return ResponseEntity.status(201)
                .body(service.create(CurrentUser.get().businessId(), r.id(), r.name(), r.phone(), r.note()));
    }

    @GetMapping("/{id}")
    CustomerService.CustomerDto get(@PathVariable UUID id) {
        return service.get(CurrentUser.get().businessId(), id);
    }

    /** Partial update: absent fields are unchanged, explicit null clears phone/note. */
    @PatchMapping("/{id}")
    CustomerService.CustomerDto patch(@PathVariable UUID id, @RequestBody Map<String, Object> body) {
        if (!(body.get("version") instanceof Number version)) {
            throw new ApiException(400, "VALIDATION_FAILED", "version required", Map.of("fields", java.util.List.of("version")));
        }
        Object archived = body.get("archived");
        return service.update(CurrentUser.get().businessId(), id, version.longValue(),
                str(body, "name"), str(body, "phone"), str(body, "note"),
                archived instanceof Boolean b ? b : null, body.containsKey("phone"), body.containsKey("note"));
    }

    private static String str(Map<String, Object> body, String key) {
        Object v = body.get(key);
        if (v != null && !(v instanceof String)) {
            throw new ApiException(400, "VALIDATION_FAILED", key + " must be text", Map.of("fields", java.util.List.of(key)));
        }
        return (String) v;
    }
}
