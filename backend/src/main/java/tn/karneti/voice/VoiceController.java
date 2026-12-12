package tn.karneti.voice;

import java.io.IOException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import tn.karneti.auth.CurrentUser;
import tn.karneti.common.ApiException;

@RestController
@RequestMapping("/api/v1/voice-notes")
public class VoiceController {

    public record ReviewRequest(long version, String editedNote, List<VoiceService.Item> items) {}

    private final VoiceService voice;

    public VoiceController(VoiceService voice) {
        this.voice = voice;
    }

    /** 202: queued for transcription; poll GET /voice-notes/{id}. Same clientVoiceId = same note. */
    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    ResponseEntity<VoiceService.VoiceNoteDto> upload(@RequestPart("audio") MultipartFile audio,
                                                     @RequestParam UUID clientVoiceId,
                                                     @RequestParam(defaultValue = "false") boolean consent,
                                                     @RequestParam Integer durationMs) throws IOException {
        CurrentUser u = CurrentUser.get();
        return ResponseEntity.accepted().body(voice.upload(u.businessId(), u.userId(), clientVoiceId, consent,
                durationMs, audio.getBytes()));
    }

    @GetMapping("/{id}")
    VoiceService.VoiceNoteDto get(@PathVariable UUID id) {
        return voice.get(CurrentUser.get().businessId(), id);
    }

    /** Authorized playback only, never cached. */
    @GetMapping("/{id}/audio")
    ResponseEntity<byte[]> audio(@PathVariable UUID id) {
        var a = voice.audio(CurrentUser.get().businessId(), id);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .contentType(MediaType.parseMediaType(a.contentType())).body(a.bytes());
    }

    @PatchMapping("/{id}/review")
    VoiceService.VoiceNoteDto review(@PathVariable UUID id, @RequestBody ReviewRequest r) {
        if (r == null) throw new ApiException(400, "VALIDATION_FAILED", "Body required");
        return voice.review(CurrentUser.get().businessId(), id, r.version(), r.editedNote(), r.items());
    }

    @PostMapping("/{id}/retry")
    VoiceService.VoiceNoteDto retry(@PathVariable UUID id) {
        return voice.retry(CurrentUser.get().businessId(), id);
    }
}
