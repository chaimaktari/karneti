package tn.karneti.voice;

/** Recognizes the audio container from its first bytes; the declared content type is not trusted. */
final class AudioSniffer {

    private AudioSniffer() {}

    static String contentType(byte[] b) {
        if (b.length < 12) return null;
        if (u(b[0]) == 0x1A && u(b[1]) == 0x45 && u(b[2]) == 0xDF && u(b[3]) == 0xA3) return "audio/webm";
        if (b[0] == 'O' && b[1] == 'g' && b[2] == 'g' && b[3] == 'S') return "audio/ogg";
        if (b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F' && b[8] == 'W' && b[9] == 'A' && b[10] == 'V' && b[11] == 'E') {
            return "audio/wav";
        }
        if (b[4] == 'f' && b[5] == 't' && b[6] == 'y' && b[7] == 'p') return "audio/mp4";
        if (b[0] == 'I' && b[1] == 'D' && b[2] == '3') return "audio/mpeg";
        if (u(b[0]) == 0xFF && (u(b[1]) & 0xF6) == 0xF0) return "audio/aac"; // ADTS
        if (u(b[0]) == 0xFF && (u(b[1]) & 0xE0) == 0xE0) return "audio/mpeg"; // MPEG frame sync
        return null;
    }

    private static int u(byte x) {
        return x & 0xFF;
    }
}
