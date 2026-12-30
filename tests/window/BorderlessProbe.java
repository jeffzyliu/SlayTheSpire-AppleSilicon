import org.lwjgl.BufferUtils;
import org.lwjgl.input.Cursor;
import org.lwjgl.input.Keyboard;
import org.lwjgl.input.Mouse;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;

/**
 * Opens a window as the game does, with an invisible pointer: "full" and "small" without a frame, "framed" with one. On the stand-in
 * desktop it then prints what watch.m prints on the real one; there it waits to be watched. See ../test-borderless.sh.
 */
public class BorderlessProbe {
    public static void main(String[] args) throws Exception {
        DisplayMode screen = Display.getDesktopDisplayMode();
        boolean full = args[0].equals("full");
        // in HiDPI mode the game does not ask for this, and must get it
        if (args[0].equals("small") || full && !new java.io.File("hidpi").exists()) System.setProperty("org.lwjgl.opengl.Window.undecorated", "true");
        Display.setDisplayMode(full ? screen : new DisplayMode(screen.getWidth() - 200, screen.getHeight() - 200));
        if (StandInDesktop.isLoaded()) StandInDesktop.moveMouse(500, 500);
        Display.create();
        Mouse.setNativeCursor(new Cursor(16, 16, 0, 0, 1, BufferUtils.createIntBuffer(256), null));

        if (StandInDesktop.isLoaded()) {
            changeFocusAndPointer();
            System.exit(0);
        }
        while (!Display.isCloseRequested()) draw(1000);
    }

    private static void changeFocusAndPointer() {
        report("with the focus");
        StandInDesktop.otherApp(true);
        report("without it");
        StandInDesktop.otherApp(false);
        report("with it again");

        StandInDesktop.palette(true);
        report("under a palette");
        StandInDesktop.palette(false);
        report("after the palette");

        StandInDesktop.showArrow();
        report("after another program showed the arrow");

        StandInDesktop.otherApp(true);
        draw(300);
        StandInDesktop.click();
        report("after a click");

        StandInDesktop.moveMouse(501, 500); // LWJGL drops the first movement after it opened the mouse, and a turn of the wheel counts as one
        while (Mouse.next()) { }
        while (Keyboard.next()) { }
        StandInDesktop.click();
        StandInDesktop.rightClick();
        StandInDesktop.scroll(1);
        StandInDesktop.scroll(-1);
        StandInDesktop.type("a", 0);
        StandInDesktop.shift(true);
        StandInDesktop.shift(false);
        draw(300);
        StringBuilder input = new StringBuilder("input:");
        while (Mouse.next()) {
            if (Mouse.getEventButton() >= 0) input.append(" button ").append(Mouse.getEventButton()).append(Mouse.getEventButtonState() ? " down" : " up");
            if (Mouse.getEventDWheel() != 0) input.append(" wheel ").append(Mouse.getEventDWheel() > 0 ? "up" : "down");
        }
        while (Keyboard.next()) input.append(" key ").append(Keyboard.getKeyName(Keyboard.getEventKey())).append(Keyboard.getEventKeyState() ? " down" : " up");
        System.out.println(input);

        StandInDesktop.moveMouse(500, 500);
        StandInDesktop.cover(true);
        draw(500);
        System.out.println("under another window: mouse " + (Mouse.isInsideWindow() ? "inside" : "outside"));
        StandInDesktop.cover(false);
        draw(500);
        System.out.println("after that window: mouse " + (Mouse.isInsideWindow() ? "inside" : "outside"));

        arrange(0, "made to fill the screen");
        arrange(1, "moved aside");
        arrange(0, "made to fill it again");
        arrange(2, "made small");
    }

    private static void arrange(int how, String when) {
        StandInDesktop.arrange(how);
        draw(500);
        String missionControl = how == 0 ? ", Mission Control " + (StandInDesktop.inMissionControl() ? "shows it" : "leaves it out") : "";
        System.out.println(when + ": level " + StandInDesktop.windowLevel() + missionControl);
    }

    private static void report(String when) {
        draw(500);
        System.out.println(when + ": level " + StandInDesktop.windowLevel() + ", pointer " + (StandInDesktop.pointerVisible() ? "visible" : "invisible"));
    }

    private static void draw(int millis) {
        for (long end = System.currentTimeMillis() + millis; System.currentTimeMillis() < end; Display.sync(60)) {
            GL11.glClearColor(0, 0, 0.3f, 1);
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            Display.update();
        }
    }
}
