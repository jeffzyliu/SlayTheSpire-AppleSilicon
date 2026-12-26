import org.lwjgl.BufferUtils;
import org.lwjgl.input.Mouse;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;
import java.nio.ByteBuffer;

/** Prints which sizes and mouse positions a program sees in HiDPI mode and without it. See ../test-hidpi.sh. */
public class HidpiProbe {
    public static void main(String[] args) throws Exception {
        DisplayMode screen = Display.getDesktopDisplayMode();
        System.out.println("desktop " + screen.getWidth() + "x" + screen.getHeight());
        Display.create();
        look("window", new DisplayMode(1200, 800));
        System.setProperty("org.lwjgl.opengl.Window.undecorated", "true");
        look("borderless", screen);
        Display.setFullscreen(true);
        look("fullscreen", screen);
        System.exit(0);
    }

    private static void look(String name, DisplayMode mode) throws Exception {
        if (!Display.isFullscreen()) Display.setDisplayMode(mode);
        draw(1500);
        int w = Display.getWidth(), h = Display.getHeight();
        GL11.glViewport(0, 0, w, h);
        GL11.glClearColor(0, 1, 0, 1);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        ByteBuffer pixel = BufferUtils.createByteBuffer(4);
        GL11.glReadPixels(w - 1, h - 1, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
        boolean whole = (pixel.get(1) & 255) == 255;

        // LWJGL for the Mac sets the pointer from the top, but reports it from the bottom; a new mouse asks macOS where it is
        int x = w / 4, y = h / 4;
        Mouse.setCursorPosition(x, h - y);
        draw(300);
        Mouse.destroy();
        Mouse.create();
        draw(100);
        boolean fits = Math.abs(Mouse.getX() - x) <= 2 && Math.abs(Mouse.getY() - y) <= 2;
        System.out.println(name + " " + w + "x" + h + ", last pixel " + (whole ? "drawn" : "missing")
            + ", mouse " + (fits ? "fits" : "at " + Mouse.getX() + "," + Mouse.getY() + " instead of " + x + "," + y));
    }

    private static void draw(int millis) throws Exception {
        for (long end = System.currentTimeMillis() + millis; System.currentTimeMillis() < end; Thread.sleep(10)) {
            GL11.glClearColor(0, 0, 0.3f, 1);
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            Display.update();
        }
    }
}
