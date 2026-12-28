import org.lwjgl.input.Mouse;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;

/** Lets macOS change the window while the game's thread uses it, which must not end the program. See ../test-races.sh. */
public class RaceProbe {
    public static void main(String[] args) throws Exception {
        if (args[0].equals("size")) changeSizeWhileDrawing();
        else sendInputWhileWindowsOpenAndClose();
        System.out.println("done");
        System.exit(0);
    }

    private static void changeSizeWhileDrawing() throws Exception {
        Display.setDisplayMode(new DisplayMode(800, 500));
        Display.setResizable(true);
        Display.create();
        StandInDesktop.resizeOften(5);
        int changes = 0;
        for (long end = System.currentTimeMillis() + 20000; System.currentTimeMillis() < end; ) {
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            // many short batches: the more time the thread spends in OpenGL, the likelier a change hits it there
            for (int i = 0; i < 400; i++) {
                GL11.glBegin(GL11.GL_TRIANGLES);
                GL11.glVertex2f(-1, -1);
                GL11.glVertex2f(1, -1);
                GL11.glVertex2f(0, 1);
                GL11.glEnd();
                if (i % 50 == 0) GL11.glFlush();
            }
            Display.update();
            if (Display.wasResized()) changes++;
        }
        expectMany("changes of the size", changes);
    }

    private static void sendInputWhileWindowsOpenAndClose() throws Exception {
        java.awt.Toolkit.getDefaultToolkit(); // starts the main thread's event loop, which the timer needs
        StandInDesktop.mouseOften(1);
        int events = 0;
        for (int round = 0; round < 30; round++) {
            Display.setDisplayMode(new DisplayMode(800, 500));
            Display.create();
            for (int frame = 0; frame < 5; frame++) {
                GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
                Display.update();
                while (Mouse.next()) events++;
                Thread.sleep(5);
            }
            Display.destroy();
        }
        expectMany("events of the mouse", events);
    }

    private static void expectMany(String what, int count) {
        if (count >= 20) return;
        System.out.println("only " + count + " " + what + " arrived");
        System.exit(1);
    }
}
