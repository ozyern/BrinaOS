import java.awt.*;
import java.awt.image.*;
import java.io.*;
import java.util.*;
import javax.imageio.*;
import javax.imageio.stream.ImageOutputStream;

/**
 * The ColorOS 17 About card artwork from a picture made for the COS16 card.
 *
 * COS17's card is a square (about_device_top_video_last_frame_17, 1080x1080,
 * shown when the card video is absent) with the OS logotype across its middle.
 * A square crop of the 984x840 COS16 art puts the logotype over the subject's
 * face, and the picture is not tall enough to crop lower. So the picture is fit
 * to the full width at the top - which lifts the face clear of the logotype -
 * and the strip left below is continued with a mirrored, blurred and darkened
 * copy of its bottom edge, blended in over a long gradient so there is no seam.
 * That band also sits behind "Version up to date", which helps it read.
 *
 *   java Card17.java <src> <out.jpg> <size> [quality] [darken]
 *
 * darken is the brightness kept in the extension (default 0.7).
 */
public class Card17 {
    public static void main(String[] a) throws Exception {
        BufferedImage src = ImageIO.read(new File(a[0]));
        String out = a[1];
        int N = Integer.parseInt(a[2]);
        float q = a.length > 3 ? Float.parseFloat(a[3]) : 0.92f;
        double dark = a.length > 4 ? Double.parseDouble(a[4]) : 0.7;

        int h = (int) Math.round(src.getHeight() * (double) N / src.getWidth());
        if (h >= N) throw new IllegalArgumentException("source is not wider than square; use Crop.java");
        BufferedImage top = scale(src, N, h);

        // mirrored continuation, blurred and darkened
        int ext = N - h, sh = Math.min(h, ext * 2);
        BufferedImage mir = new BufferedImage(N, ext, BufferedImage.TYPE_INT_RGB);
        for (int y = 0; y < ext; y++) for (int x = 0; x < N; x++) mir.setRGB(x, y, top.getRGB(x, h - 1 - Math.min(y, sh - 1)));
        int[][] full = new int[N][N];
        for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) full[y][x] = y < h ? top.getRGB(x, y) : mir.getRGB(x, y - h);
        int r = Math.max(8, N / 45);
        int[][] blurred = blur(full, r);

        // blend: sharp above (h - fade), blurred + darkened below h, smoothstep between
        int fade = Math.max(40, N / 9);
        BufferedImage dst = new BufferedImage(N, N, BufferedImage.TYPE_INT_RGB);
        for (int y = 0; y < N; y++) {
            double t = (y - (h - fade)) / (double) fade;
            t = Math.max(0, Math.min(1, t)); t = t * t * (3 - 2 * t);
            double k = 1 - (1 - dark) * t;
            for (int x = 0; x < N; x++) {
                int s = full[y][x], b = blurred[y][x], o = 0;
                for (int sft = 0; sft <= 16; sft += 8) {
                    double v = ((s >> sft & 255) * (1 - t) + (b >> sft & 255) * t) * k;
                    o |= (int) Math.round(Math.max(0, Math.min(255, v))) << sft;
                }
                dst.setRGB(x, y, o);
            }
        }
        write(dst, out, q);
        System.out.printf("wrote %s %dx%d (picture %dx%d at top, %d px continued)%n", out, N, N, N, h, ext);
    }

    static BufferedImage scale(BufferedImage s, int w, int h) {
        BufferedImage d = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = d.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.drawImage(s, 0, 0, w, h, null); g.dispose();
        return d;
    }

    /** three box blurs ~ gaussian, per channel, edges clamped */
    static int[][] blur(int[][] p, int r) {
        int[][] o = p;
        for (int i = 0; i < 3; i++) o = box(transpose(box(transpose(o), r)), r);
        return o;
    }

    static int[][] transpose(int[][] p) {
        int H = p.length, W = p[0].length; int[][] o = new int[W][H];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) o[x][y] = p[y][x];
        return o;
    }

    static int[][] box(int[][] p, int r) {
        int H = p.length, W = p[0].length; int[][] o = new int[H][W];
        for (int y = 0; y < H; y++) {
            long[] s = new long[3];
            for (int i = -r; i <= r; i++) add(s, p[y][Math.max(0, Math.min(W - 1, i))], 1);
            for (int x = 0; x < W; x++) {
                int n = 2 * r + 1;
                o[y][x] = (int) (s[0] / n) << 16 | (int) (s[1] / n) << 8 | (int) (s[2] / n);
                add(s, p[y][Math.min(W - 1, x + r + 1)], 1);
                add(s, p[y][Math.max(0, x - r)], -1);
            }
        }
        return o;
    }

    static void add(long[] s, int c, int sign) { s[0] += sign * (c >> 16 & 255); s[1] += sign * (c >> 8 & 255); s[2] += sign * (c & 255); }

    static void write(BufferedImage im, String out, float q) throws IOException {
        ImageWriter w = ImageIO.getImageWritersByFormatName("jpeg").next();
        ImageWriteParam p = w.getDefaultWriteParam();
        p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT); p.setCompressionQuality(q);
        try (ImageOutputStream os = ImageIO.createImageOutputStream(new File(out))) { w.setOutput(os); w.write(null, new IIOImage(im, null, null), p); }
        w.dispose();
    }
}
