import org.lwjgl.BufferUtils;
import org.lwjgl.input.Cursor;
import org.lwjgl.input.Mouse;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;

/** Opens a window as the game does, with an invisible pointer: "full" and "small" without a frame, "framed" with one. See ../test-borderless.sh. */
public class BorderlessProbe {
    public static void main(String[] args) throws Exception {
        DisplayMode screen = Display.getDesktopDisplayMode();
        boolean full = args[0].equals("full");
        // in HiDPI mode the game does not ask for this, and must get it
        if (args[0].equals("small") || full && !new java.io.File("hidpi").exists()) System.setProperty("org.lwjgl.opengl.Window.undecorated", "true");
        Display.setDisplayMode(full ? screen : new DisplayMode(screen.getWidth() - 200, screen.getHeight() - 200));
        Display.create();
        Mouse.setNativeCursor(new Cursor(16, 16, 0, 0, 1, BufferUtils.createIntBuffer(256), null));
        while (!Display.isCloseRequested()) {
            GL11.glClearColor(0, 0, 0.3f, 1);
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            Display.update();
            Display.sync(60);
        }
    }
}
