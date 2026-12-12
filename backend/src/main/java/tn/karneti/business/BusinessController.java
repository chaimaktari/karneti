package tn.karneti.business;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import tn.karneti.auth.CurrentUser;

@RestController
@RequestMapping("/api/v1")
public class BusinessController {

    public record OnboardingRequest(@NotNull String trade, @NotNull String language) {}

    public record SettingsPatch(@NotNull Long version, Boolean limitEnabled, tn.karneti.common.Money limitAmount,
                                String trade, String language) {}

    private final BusinessService service;

    public BusinessController(BusinessService service) {
        this.service = service;
    }

    @PostMapping("/onboarding")
    BusinessService.Profile onboard(@Valid @RequestBody OnboardingRequest r) {
        CurrentUser u = CurrentUser.get();
        return service.onboard(u.businessId(), u.userId(), r.trade(), r.language());
    }

    @GetMapping("/business/settings")
    BusinessService.Profile settings() {
        CurrentUser u = CurrentUser.get();
        return service.profile(u.businessId(), u.userId());
    }

    @org.springframework.web.bind.annotation.PatchMapping("/business/settings")
    BusinessService.Profile patch(@Valid @RequestBody SettingsPatch r) {
        CurrentUser u = CurrentUser.get();
        return service.update(u.businessId(), u.userId(), r.version(), r.limitEnabled(), r.limitAmount(), r.trade(), r.language());
    }
}
