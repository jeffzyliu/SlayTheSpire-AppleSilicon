import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/**
 * Compares the pictures of two scripted games: map-*.png and end.png, which show the map. Two good games differ in up to 11%,
 * because textures that load in another order take other random numbers. Without a quarter of the picture it is 19% or more. The legend
 * of the map has no such difference, and its text tells whether the letters are right. The menu and the fights differ too much.
 * Usage: PictureDiff REFERENCE_FOLDER FOLDER
 */
public final class PictureDiff {
    public static void main(String[] args) throws Exception {
        int compared = 0;
        for (File reference : new File(args[0]).listFiles()) {
            if (!reference.getName().matches("(map-\\d+|end)\\.png")) continue;
            BufferedImage expected = ImageIO.read(reference), seen = ImageIO.read(new File(args[1], reference.getName()));
            if (expected.getWidth() != 1280 || expected.getHeight() != 720 || seen.getWidth() != 1280 || seen.getHeight() != 720)
                fail(reference.getName() + " is not 1280x720");
            expectAlike(reference.getName(), expected, seen, 15);
            expectAlike("the legend in " + reference.getName(), expected.getSubimage(1040, 190, 140, 280), seen.getSubimage(1040, 190, 140, 280), 5);
            compared++;
        }
        if (compared < 2) fail("no pictures in " + args[0]);
        System.out.println("alike: " + compared + " pictures");
    }

    private static void expectAlike(String name, BufferedImage expected, BufferedImage seen, int limit) {
        int percent = difference(expected, seen);
        if (percent > limit) fail(name + " differs in " + percent + "% of its pixels: look at the pictures in work/runs and work/pictures");
    }

    private static int difference(BufferedImage a, BufferedImage b) {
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
