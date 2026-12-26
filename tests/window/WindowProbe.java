import java.nio.ByteBuffer;
import org.lwjgl.BufferUtils;
import org.lwjgl.input.Mouse;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;

/** Drives the window code of LWJGL the way the game's settings do, and prints what it sees. See ../test-window.sh. */
public class WindowProbe {
    public static void main(String[] args) throws Exception {
        Display.setTitle("LWJGL window test");
        Display.setDisplayMode(new DisplayMode(640, 360));
        Display.create();
        report("created");
        Display.setResizable(true);
        report("resizable");
        Display.setResizable(false);
        report("not resizable");
        Display.setDisplayMode(new DisplayMode(960, 540));
        report("resized");
        Display.setLocation(40, 60);
        report("moved");
        Display.setVSyncEnabled(true);
        long start = System.nanoTime();
        for (int i = 0; i < 60; i++) frame(0, 1, 0);
        double seconds = (System.nanoTime() - start) / 1e9;
        System.out.println("vsync " + (seconds > 0.4 ? "waits" : "does not wait"));
        Display.setVSyncEnabled(false);
        if (args[0].equals("fullscreen")) {
            Display.setDisplayModeAndFullscreen(Display.getDesktopDisplayMode());
            System.out.println("fullscreen " + Display.isFullscreen());
            for (int i = 0; i < 10; i++) frame(0, 0, 1);
            Display.setFullscreen(false);
            Display.setDisplayMode(new DisplayMode(960, 540));
            report("back in a window");
        }
        Mouse.setGrabbed(false);
        Display.destroy();
        Display.setDisplayMode(new DisplayMode(640, 360));
        Display.create();
        report("created again");
        Display.destroy();
        System.out.println("done");
        System.exit(0); // as the game does; without it, a thread of AWT can keep the program alive
    }

    private static void frame(float r, float g, float b) {
        GL11.glViewport(0, 0, Display.getWidth(), Display.getHeight());
        GL11.glClearColor(r, g, b, 1);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        Display.update();
    }

    /** Draws red, reads a corner pixel back and prints size, scale and that pixel. */
    private static void report(String step) throws Exception {
        for (int i = 0; i < 5; i++) {
            frame(1, 0, 0);
            Thread.sleep(20);
        }
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        ByteBuffer pixel = BufferUtils.createByteBuffer(4);
        GL11.glReadPixels(Display.getWidth() - 1, Display.getHeight() - 1, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
        System.out.println(step + ": " + Display.getWidth() + "x" + Display.getHeight() + ", scale " + Display.getPixelScaleFactor()
            + ", resizable " + Display.isResizable() + ", visible " + Display.isVisible()
            + ", corner " + (pixel.get(0) & 255) + "," + (pixel.get(1) & 255) + "," + (pixel.get(2) & 255)
            + ", GL error " + GL11.glGetError());
    }
}
