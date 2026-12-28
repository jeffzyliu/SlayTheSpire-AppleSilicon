import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/**
 * Compares the pictures of two scripted games: map-*.png and end.png. The map moves a little with time: up to 7% of a
 * picture then differs. With red and blue swapped, or black, it is more than half. The menu and the fights move too much.
 * Usage: PictureDiff REFERENCE_FOLDER FOLDER
 */
public final class PictureDiff {
    public static void main(String[] args) throws Exception {
        int compared = 0;
        for (File reference : new File(args[0]).listFiles()) {
            if (!reference.getName().matches("(map-\\d+|end)\\.png")) continue;
            int percent = difference(ImageIO.read(reference), ImageIO.read(new File(args[1], reference.getName())));
            if (percent > 30) fail(reference.getName() + " differs in " + percent + "% of its pixels: compare " + args[0] + " with " + args[1]);
            compared++;
        }
        if (compared < 2) fail("no pictures in " + args[0]);
        System.out.println("alike: " + compared + " pictures");
    }

    private static int difference(BufferedImage a, BufferedImage b) {
        if (a.getWidth() != b.getWidth() || a.getHeight() != b.getHeight()) return 100;
        long different = 0;
        for (int y = 0; y < a.getHeight(); y++) {
            for (int x = 0; x < a.getWidth(); x++) {
                int p = a.getRGB(x, y), q = b.getRGB(x, y);
                if (far(p, q, 16) || far(p, q, 8) || far(p, q, 0)) different++;
            }
        }
        return (int) (100 * different / (a.getWidth() * (long) a.getHeight()));
    }

    private static boolean far(int p, int q, int shift) {
        return Math.abs((p >> shift & 255) - (q >> shift & 255)) > 8;
    }

    private static void fail(String why) {
        System.err.println("DIFFERENT: " + why);
        System.exit(1);
    }
}
