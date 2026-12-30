import org.lwjgl.input.Keyboard;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;

// See test-leaks.sh. Prints what is left of closed windows, and of many key events.
public class LeakProbe {
    public static void main(String[] args) throws Exception {
        System.setProperty("org.lwjgl.opengl.Window.undecorated", "true");
        Display.setDisplayMode(new DisplayMode(800, 500));
        Display.create();
        draw(300);

        for (int i = 0; i < 10; i++) {
            Display.setDisplayMode(new DisplayMode(600 + i % 2 * 100, 400)); // LWJGL closes the window and opens another one
            draw(200);
            StandInDesktop.viewsAlive();
        }
        draw(2500); // a closed window is freed a second later
        System.out.println("views after 10 new windows: " + StandInDesktop.viewsAlive());

        StringBuilder text = new StringBuilder();
        for (int i = 0; i < 100000; i++) text.append('a');
        type(text.toString(), 5); // whatever is made once
        long before = usedMegabytes();
        type(text.toString(), 100);
        long grown = usedMegabytes() - before;
        if (!Keyboard.next()) System.out.println("key events: none arrived");
        else System.out.println("key events: " + (grown < 10 ? "freed" : grown + " MB kept"));
        System.exit(0);
    }

    private static void type(String text, int times) {
        for (int i = 0; i < times; i++) {
            StandInDesktop.type(text, 0);
            if (i % 10 == 9) draw(50);
        }
        draw(300);
    }

    private static long usedMegabytes() {
        for (int i = 0; i < 3; i++) System.gc();
        return (Runtime.getRuntime().totalMemory() - Runtime.getRuntime().freeMemory()) >> 20;
    }

    private static void draw(int millis) {
        for (long end = System.currentTimeMillis() + millis; System.currentTimeMillis() < end; Display.sync(60)) {
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            Display.update();
        }
    }
}
