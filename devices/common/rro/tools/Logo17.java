import java.awt.*;
import java.awt.geom.*;
import java.awt.image.*;
import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.regex.*;
import javax.imageio.ImageIO;

/**
 * The ColorOS 17 About card wordmark (Settings drawable/brand_logo, a PNG).
 *
 * COS17 dropped the brand_logo vectors COS16 had: the card's coloros_logo
 * ImageView now shows a 663x183 bitmap with a pale lavender-pink fill and a
 * soft dark glow. This redraws that bitmap with another wordmark (Brand.java's
 * BrinaOS vector) at exactly the stock size:
 *
 *  - scale: the stock ColorOS outlines (Settings drawable/coloros_15, a vector
 *    with the same glyphs) are fitted to the stock bitmap's ink box, and the
 *    new wordmark is drawn at that scale, so its letters are the same height
 *    and weight as the stock ones;
 *  - position: centred on the stock ink box;
 *  - fill: the stock fill colour at each pixel, spread smoothly over the
 *    canvas so letters that stock has no ink under get the same gradient;
 *  - glow: the stock one is a blurred, slightly lowered copy of the glyphs in
 *    near black; the blur, offset and strength are fitted to the stock bitmap
 *    (printed as the residual) and redrawn under the new glyphs.
 *
 *   java Logo17.java <stock brand_logo.png> <stock coloros_15.xml> <wordmark.xml> <out.png> [preview.png] [--fill=#RRGGBB]
 *
 * --fill replaces the stock fill gradient with one flat colour: the stock
 * lavender-pink is tuned to the stock artwork and looks tinted on a photo.
 */
public class Logo17 {
    public static void main(String[] args) throws Exception {
        Color flat = null;
        java.util.List<String> pos = new ArrayList<>();
        for (String s : args) { if (s.startsWith("--fill=")) flat = Color.decode(s.substring(7)); else pos.add(s); }
        String[] a = pos.toArray(new String[0]);
        BufferedImage stock = ImageIO.read(new File(a[0]));
        int W = stock.getWidth(), H = stock.getHeight();
        float[][] sA = new float[H][W], sR = new float[H][W], sG = new float[H][W], sB = new float[H][W];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            int c = stock.getRGB(x, y);
            sA[y][x] = (c >>> 24) / 255f; sR[y][x] = (c >> 16 & 255); sG[y][x] = (c >> 8 & 255); sB[y][x] = (c & 255);
        }
        // stock ink box: the glyphs are opaque, the glow never passes ~0.4
        int[] box = bbox(sA, 0.5f);

        Shape ref = shapes(read(a[1]));
        Rectangle2D rb = ref.getBounds2D();
        double scale = ((box[2] - box[0] + 1) / rb.getWidth() + (box[3] - box[1] + 1) / rb.getHeight()) / 2;
        // fit the stock outlines over the stock ink, then refine the offset to the
        // best overlap (sub-pixel), so the scale and the glow fit are both honest
        double bx = box[0] - rb.getX() * scale, by = box[1] - rb.getY() * scale;
        double best = -1, ox = 0, oy = 0;
        for (double dx = -1.5; dx <= 1.5; dx += 0.25) for (double dy = -1.5; dy <= 1.5; dy += 0.25) {
            float[][] m = mask(ref, scale, bx + dx, by + dy, W, H);
            double s = 0;
            for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) s += Math.min(m[y][x], sA[y][x]);
            if (s > best) { best = s; ox = dx; oy = dy; }
        }
        bx += ox; by += oy;
        float[][] refM = mask(ref, scale, bx, by, W, H);

        // glow: alpha outside the glyphs = k * blur(glyphs shifted down by d, sigma)
        // fitted only away from the glyph edges (anti-aliasing would swamp it)
        float[][] near = blur(refM, 1.5);
        boolean[][] far = new boolean[H][W]; int nfar = 0;
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (near[y][x] < 0.002f) { far[y][x] = true; nfar++; }
        double[] fit = null; double err = Double.MAX_VALUE;
        for (double sigma = 3; sigma <= 24; sigma += 1) for (int d = 0; d <= 14; d += 1) {
            float[][] g = blur(shift(refM, d), sigma);
            double num = 0, den = 0;
            for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (far[y][x]) { num += g[y][x] * sA[y][x]; den += g[y][x] * g[y][x]; }
            double k = num / den, e = 0;
            for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (far[y][x]) { double r = k * g[y][x] - sA[y][x]; e += r * r; }
            if (e < err) { err = e; fit = new double[]{sigma, d, k}; }
        }
        err = err * W * H / nfar;
        double[] glowRGB = new double[3]; double gw = 0;
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (far[y][x] && sA[y][x] > 0.01) {
            double w = sA[y][x]; glowRGB[0] += sR[y][x] * w; glowRGB[1] += sG[y][x] * w; glowRGB[2] += sB[y][x] * w; gw += w; }
        for (int i = 0; i < 3; i++) glowRGB[i] /= gw;

        // fill: stock colour where stock is solid ink, normalised-blur spread elsewhere
        float[][] solid = new float[H][W], fr = new float[H][W], fg = new float[H][W], fb = new float[H][W];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (refM[y][x] > 0.99f && sA[y][x] > 0.99f) {
            solid[y][x] = 1; fr[y][x] = sR[y][x]; fg[y][x] = sG[y][x]; fb[y][x] = sB[y][x]; }
        float[][] ws = blur(solid, 14), rs = blur(fr, 14), gs = blur(fg, 14), bs = blur(fb, 14);
        float[][] ws2 = blur(solid, 60), rs2 = blur(fr, 60), gs2 = blur(fg, 60), bs2 = blur(fb, 60);

        Shape word = shapes(read(a[2]));
        Rectangle2D wb = word.getBounds2D();
        double cx = bx + (rb.getX() + rb.getWidth() / 2) * scale, cy = by + rb.getY() * scale; // centre x, cap top
        double tx = cx - (wb.getX() + wb.getWidth() / 2) * scale;
        double ty = cy - rb.getY() * scale; // same vertical metrics: both wordmarks share baseline and cap height
        float[][] m = mask(word, scale, tx, by, W, H);
        float[][] glow = blur(shift(m, (int) fit[1]), fit[0]);

        BufferedImage out = new BufferedImage(W, H, BufferedImage.TYPE_INT_ARGB);
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            double ga = Math.min(1, fit[2] * glow[y][x]), fa = m[y][x];
            double r, g, b;
            if (ws[y][x] > 1e-3) { r = rs[y][x] / ws[y][x]; g = gs[y][x] / ws[y][x]; b = bs[y][x] / ws[y][x]; }
            else { r = rs2[y][x] / Math.max(ws2[y][x], 1e-6); g = gs2[y][x] / Math.max(ws2[y][x], 1e-6); b = bs2[y][x] / Math.max(ws2[y][x], 1e-6); }
            if (flat != null) { r = flat.getRed(); g = flat.getGreen(); b = flat.getBlue(); }
            // fill over glow ("source over")
            double oa = fa + ga * (1 - fa);
            int A = (int) Math.round(oa * 255), R = 0, G = 0, B = 0;
            if (oa > 0) {
                R = (int) Math.round((r * fa + glowRGB[0] * ga * (1 - fa)) / oa);
                G = (int) Math.round((g * fa + glowRGB[1] * ga * (1 - fa)) / oa);
                B = (int) Math.round((b * fa + glowRGB[2] * ga * (1 - fa)) / oa);
            }
            out.setRGB(x, y, A << 24 | clamp(R) << 16 | clamp(G) << 8 | clamp(B));
        }
        ImageIO.write(out, "png", new File(a[3]));
        System.out.printf("stock ink %d,%d-%d,%d  scale %.4f  glow sigma %.0f down %.0f k %.3f rgb %.0f/%.0f/%.0f (residual %.3f)%n",
            box[0], box[1], box[2], box[3], scale, fit[0], fit[1], fit[2], glowRGB[0], glowRGB[1], glowRGB[2], Math.sqrt(err / (W * H)));
        System.out.printf("wrote %s  %dx%d, wordmark %.0f px wide (stock %.0f)%n", a[3], W, H, wb.getWidth() * scale, rb.getWidth() * scale);

        if (a.length > 4) { // stock above, new below, on the card's purple
            BufferedImage p = new BufferedImage(W, H * 2, BufferedImage.TYPE_INT_RGB);
            Graphics2D g2 = p.createGraphics();
            g2.setColor(new Color(0x5a3f9e)); g2.fillRect(0, 0, W, H * 2);
            g2.drawImage(stock, 0, 0, null); g2.drawImage(out, 0, H, null); g2.dispose();
            ImageIO.write(p, "png", new File(a[4]));
        }
    }

    static int clamp(int v) { return Math.max(0, Math.min(255, v)); }

    static int[] bbox(float[][] m, float t) {
        int x0 = Integer.MAX_VALUE, y0 = x0, x1 = -1, y1 = -1;
        for (int y = 0; y < m.length; y++) for (int x = 0; x < m[0].length; x++) if (m[y][x] >= t) {
            x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
        return new int[]{x0, y0, x1, y1};
    }

    static float[][] shift(float[][] m, int d) {
        int H = m.length, W = m[0].length; float[][] o = new float[H][W];
        for (int y = 0; y < H; y++) if (y - d >= 0) o[y] = m[y - d].clone();
        return o;
    }

    static float[][] blur(float[][] m, double sigma) {
        int H = m.length, W = m[0].length, r = (int) Math.ceil(sigma * 3);
        double[] k = new double[2 * r + 1]; double s = 0;
        for (int i = -r; i <= r; i++) { k[i + r] = Math.exp(-i * i / (2 * sigma * sigma)); s += k[i + r]; }
        for (int i = 0; i < k.length; i++) k[i] /= s;
        float[][] t = new float[H][W], o = new float[H][W];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { double v = 0;
            for (int i = -r; i <= r; i++) { int xx = x + i; if (xx >= 0 && xx < W) v += m[y][xx] * k[i + r]; } t[y][x] = (float) v; }
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { double v = 0;
            for (int i = -r; i <= r; i++) { int yy = y + i; if (yy >= 0 && yy < H) v += t[yy][x] * k[i + r]; } o[y][x] = (float) v; }
        return o;
    }

    /** coverage of the shape at the given scale/offset, 4x4 supersampled */
    static float[][] mask(Shape s, double scale, double tx, double ty, int W, int H) {
        int SS = 4;
        BufferedImage img = new BufferedImage(W * SS, H * SS, BufferedImage.TYPE_BYTE_GRAY);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        AffineTransform t = AffineTransform.getScaleInstance(SS, SS);
        t.translate(tx, ty); t.scale(scale, scale);
        g.setColor(Color.WHITE); g.fill(t.createTransformedShape(s)); g.dispose();
        Raster r = img.getRaster(); float[][] m = new float[H][W];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { int v = 0;
            for (int j = 0; j < SS; j++) for (int i = 0; i < SS; i++) v += r.getSample(x * SS + i, y * SS + j, 0);
            m[y][x] = v / (255f * SS * SS); }
        return m;
    }

    static String read(String f) throws IOException { return new String(Files.readAllBytes(Paths.get(f)), "UTF-8"); }

    /** every <path> of a vector drawable (text XML), each with its own fillType */
    static Shape shapes(String xml) {
        Area all = new Area();
        Matcher pm = Pattern.compile("<path\\b(.*?)/?>", Pattern.DOTALL).matcher(xml);
        while (pm.find()) {
            String attrs = pm.group(1);
            Matcher d = Pattern.compile("android:pathData=\"([^\"]*)\"").matcher(attrs);
            if (!d.find()) continue;
            Path2D.Double p = parse(d.group(1));
            p.setWindingRule(attrs.contains("evenOdd") ? Path2D.WIND_EVEN_ODD : Path2D.WIND_NON_ZERO);
            all.add(new Area(p));
        }
        return all;
    }

    static class P {
        int i = 0; String s;
        P(String s){ this.s = s; }
        void ws(){ while (i < s.length() && (s.charAt(i)==' '||s.charAt(i)==','||s.charAt(i)=='\t'||s.charAt(i)=='\n')) i++; }
        boolean more(){ ws(); return i < s.length(); }
        boolean cmd(){ ws(); return i < s.length() && Character.isLetter(s.charAt(i)); }
        double num(){
            ws();
            int st = i;
            if (i < s.length() && (s.charAt(i)=='-'||s.charAt(i)=='+')) i++;
            while (i < s.length() && (Character.isDigit(s.charAt(i))||s.charAt(i)=='.')) i++;
            if (i < s.length() && (s.charAt(i)=='e'||s.charAt(i)=='E')) { i++; if (s.charAt(i)=='-'||s.charAt(i)=='+') i++;
                while (i < s.length() && Character.isDigit(s.charAt(i))) i++; }
            return Double.parseDouble(s.substring(st, i));
        }
    }

    static Path2D.Double parse(String d) {
        Path2D.Double p = new Path2D.Double();
        P t = new P(d);
        double cx = 0, cy = 0, sx = 0, sy = 0, px = 0, py = 0;
        char last = 0;
        while (t.more()) {
            char c;
            if (t.cmd()) { c = t.s.charAt(t.i++); } else { c = (last=='M') ? 'L' : (last=='m' ? 'l' : last); }
            boolean rel = Character.isLowerCase(c);
            char C = Character.toUpperCase(c);
            switch (C) {
                case 'M': { double x=t.num(), y=t.num(); if(rel){x+=cx;y+=cy;} p.moveTo(x,y); cx=sx=x; cy=sy=y; px=x; py=y; break; }
                case 'L': { double x=t.num(), y=t.num(); if(rel){x+=cx;y+=cy;} p.lineTo(x,y); cx=x; cy=y; px=x; py=y; break; }
                case 'H': { double x=t.num(); if(rel)x+=cx; p.lineTo(x,cy); cx=x; px=cx; py=cy; break; }
                case 'V': { double y=t.num(); if(rel)y+=cy; p.lineTo(cx,y); cy=y; px=cx; py=cy; break; }
                case 'C': { double x1=t.num(),y1=t.num(),x2=t.num(),y2=t.num(),x=t.num(),y=t.num();
                            if(rel){x1+=cx;y1+=cy;x2+=cx;y2+=cy;x+=cx;y+=cy;}
                            p.curveTo(x1,y1,x2,y2,x,y); px=x2; py=y2; cx=x; cy=y; break; }
                case 'S': { double x2=t.num(),y2=t.num(),x=t.num(),y=t.num();
                            if(rel){x2+=cx;y2+=cy;x+=cx;y+=cy;}
                            double x1=2*cx-px, y1=2*cy-py;
                            p.curveTo(x1,y1,x2,y2,x,y); px=x2; py=y2; cx=x; cy=y; break; }
                case 'Q': { double x1=t.num(),y1=t.num(),x=t.num(),y=t.num();
                            if(rel){x1+=cx;y1+=cy;x+=cx;y+=cy;}
                            p.quadTo(x1,y1,x,y); px=x1; py=y1; cx=x; cy=y; break; }
                case 'T': { double x=t.num(),y=t.num(); if(rel){x+=cx;y+=cy;}
                            double x1=2*cx-px, y1=2*cy-py;
                            p.quadTo(x1,y1,x,y); px=x1; py=y1; cx=x; cy=y; break; }
                case 'Z': { p.closePath(); cx=sx; cy=sy; px=cx; py=cy; break; }
                default: throw new RuntimeException("cmd " + c);
            }
            last = c;
        }
        p.setWindingRule(Path2D.WIND_EVEN_ODD);
        return p;
    }
}
