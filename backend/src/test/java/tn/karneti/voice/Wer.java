package tn.karneti.voice;

import tn.karneti.customer.SearchNormalizer;

/** Word error rate on folded text (accents, harakat and Arabic letter variants ignored). */
final class Wer {

    private Wer() {}

    static double of(String reference, String hypothesis) {
        String[] r = SearchNormalizer.fold(reference).split(" ");
        String[] h = SearchNormalizer.fold(hypothesis).split(" ");
        if (r.length == 1 && r[0].isEmpty()) return h.length == 1 && h[0].isEmpty() ? 0 : 1;
        int[][] d = new int[r.length + 1][h.length + 1];
        for (int i = 0; i <= r.length; i++) d[i][0] = i;
        for (int j = 0; j <= h.length; j++) d[0][j] = j;
        for (int i = 1; i <= r.length; i++) {
            for (int j = 1; j <= h.length; j++) {
                int sub = d[i - 1][j - 1] + (r[i - 1].equals(h[j - 1]) ? 0 : 1);
                d[i][j] = Math.min(sub, Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1));
            }
        }
        return (double) d[r.length][h.length] / r.length;
    }
}
