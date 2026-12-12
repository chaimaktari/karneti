package tn.karneti.voice;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Private audio storage on the server disk, outside any served directory.
 * shortcut: local filesystem, one instance; move to an object store (encrypted bucket) when scaling out.
 */
@Component
public class AudioStore {

    private final Path root;

    public AudioStore(VoiceProperties props) {
        this.root = Path.of(props.storageDir()).toAbsolutePath().normalize();
    }

    public String put(UUID businessId, UUID voiceId, byte[] audio) {
        String key = businessId + "/" + voiceId;
        try {
            Path file = resolve(key);
            Files.createDirectories(file.getParent());
            Files.write(file, audio);
            return key;
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    public byte[] get(String key) {
        try {
            return Files.readAllBytes(resolve(key));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    public void delete(String key) {
        try {
            Files.deleteIfExists(resolve(key));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private Path resolve(String key) {
        Path p = root.resolve(key).normalize();
        if (!p.startsWith(root)) throw new IllegalArgumentException("Bad key");
        return p;
    }
}
